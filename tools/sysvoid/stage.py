"""Build upstream candidates without modifying, signing or publishing the user's checkout."""
import email.utils, os, re, subprocess, tempfile
from pathlib import Path

def git(*args, data=None):
    return subprocess.check_output(['git', *args], input=data, text=True).strip()

def contents(ref, path):
    return subprocess.check_output(['git', 'show', f'{ref}:{path}']).decode()

def stage():
    os.environ.update(GIT_TERMINAL_PROMPT='0', GIT_AUTHOR_NAME='sysVoid staging',
                      GIT_COMMITTER_NAME='sysVoid staging', GIT_AUTHOR_EMAIL='build@sysvoid.invalid',
                      GIT_COMMITTER_EMAIL='build@sysvoid.invalid')
    git('fetch','--no-tags','https://github.com/wildorigins/wildos.git',
        'refs/heads/main:refs/remotes/wildos/main')
    ours=git('rev-parse','refs/sysvoid/approved')
    base=git('rev-parse',ours+'^2')
    tip=git('rev-parse','refs/remotes/wildos/main')
    git('merge-base','--is-ancestor',base,tip)
    print('Approved',ours,'upstream',base,'latest',tip,flush=True)
    if base==tip: return
    out=Path('out/candidates')/(ours[:12]+'-'+tip[:12])
    out.mkdir(parents=True,exist_ok=True)
    if (out/'READY-FOR-REVIEW').exists():
        print('Already staged',out)
        return
    patch=git('diff','--stat',base,tip)
    (out/'changes.txt').write_text(git('log','--oneline',base+'..'+tip)+'\n'+patch+'\n')
    paths=git('diff','--name-only','--no-renames',base,tip).splitlines()
    if any(not re.fullmatch(r'packages/wildos-[a-z0-9-]+/.*',p) for p in paths):
        raise SystemExit('Review required for changes outside packages')
    changed=sorted({p.split('/')[1] for p in paths})
    if 'wildos-rdp' in changed and 'wildos-remote' not in changed: changed.append('wildos-remote')
    result=subprocess.run(['git','merge-tree','--write-tree','--name-only',ours,tip],capture_output=True,text=True)
    if result.returncode not in (0,1): raise SystemExit(result.stderr)
    tree,*conflicts=result.stdout.split('\n\n')[0].strip().splitlines()
    if any(p not in ['packages/'+n+'/debian/changelog' for n in changed] for p in conflicts):
        (out/'conflicts.txt').write_text(result.stdout)
        raise SystemExit('Review required. Conflicts: '+', '.join(conflicts))
    with tempfile.TemporaryDirectory() as tmp:
        os.environ['GIT_INDEX_FILE']=tmp+'/index'
        git('read-tree',tree)
        for name in changed:
            path='packages/'+name+'/debian/changelog'
            current=contents(ours,path)
            new=contents(tip,path)
            upversion=new.split('(')[1].split(')')[0]
            last=current.split('(')[1].split(')')[0]
            version=upversion+'+sysvoid'+str(int(last.split('+sysvoid')[-1])+1)
            old=contents(base,path)
            if not new.endswith(old): raise SystemExit('Review upstream history for '+name)
            entry=f'{name} ({version}) trixie; urgency=medium\n\n  * Stage upstream {tip[:12]} for review.\n\n -- sysVoid OS <build@sysvoid.invalid>  {email.utils.formatdate(localtime=True)}\n\n'
            blob=git('hash-object','-w','--stdin',data=entry+new[:-len(old)]+current)
            git('update-index','--add','--cacheinfo','100644,'+blob+','+path)
        tree=git('write-tree')
    del os.environ['GIT_INDEX_FILE']
    candidate=git('commit-tree',tree,'-p',ours,'-p',tip,'-m','Review upstream '+tip)
    git('update-ref','refs/sysvoid/candidate',candidate)
    git('diff','--check',ours,candidate)
    delta=git('diff','-U0',ours,candidate,'--','packages',':!*.ts',':!*/debian/changelog')
    (out/'review.txt').write_text('\n'.join(line for line in delta.splitlines()
                                  if line.startswith('+') and ('Wild OS' in line or 'WildOS' in line)))
    # No host checkout of incoming files. Only a tar stream enters a disposable builder.
    with subprocess.Popen(['git','archive',candidate,'packages','branding'],stdout=subprocess.PIPE) as src:
        subprocess.run(['sudo','-n','docker','run','--rm','-i','--network','none','--cap-drop=ALL',
            '--security-opt=no-new-privileges','--pids-limit=1024','--memory=10g','--cpus=4',
            '--user','65534:65534','-e','HOME=/tmp','-e','DEB_BUILD_OPTIONS=parallel=4',
            '-v',str(Path('tools/sysvoid/compile.sh').resolve())+':/compile:ro',
            'wildos-builder','bash','/compile',*changed],stdin=src.stdout,check=True)
        if src.wait(): raise SystemExit('Source archive failed')
    (out/'READY-FOR-REVIEW').write_text(candidate+'\n')
    print('Tests and builds passed. Review before signing:',out)

if __name__=='__main__': stage()
