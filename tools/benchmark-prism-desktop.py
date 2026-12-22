#!/usr/bin/python3
"""Run via dbus-run-session on the signed-in Prism 6.8 NVIDIA test desktop.
Measures elapsed time to first Wayland window buffer commit including process
startup. Uses a disposable home and a separate bus so commands never target
existing app instances. Leave the desktop idle during measurement.
"""
import json,time,subprocess as sp,os,tempfile,threading,re
if not os.getenv("WAYLAND_DISPLAY") or not os.getenv("XDG_RUNTIME_DIR"):
 raise SystemExit("Requires a signed-in Wayland desktop")
if os.getenv("DBUS_SESSION_BUS_ADDRESS","").startswith("unix:path="+os.environ['XDG_RUNTIME_DIR']+"/bus"):
 raise SystemExit("Use dbus-run-session -- python3 tools/benchmark-prism-desktop.py")
def cpu():
 a=list(map(int,open('/proc/stat').readline().split()[1:9]))
 return sum(a),a[3]+a[4]
def mem():
 m={l.split(':')[0]:int(l.split()[1]) for l in open('/proc/meminfo') if ':' in l}
 return round((m['MemTotal']-m['MemAvailable'])/1024)
def run(cmd):
 return sp.check_output(cmd.split(),text=True).strip()
r={'version':run('grep BUILD_ID /etc/os-release'),'gpu':run('nvidia-smi --query-gpu=driver_version --format=csv,noheader'),'boot':run('systemd-analyze time'),'profile':run('powerprofilesctl get')}
samples=[]
for _ in range(6):
 s,i=cpu();time.sleep(5);t,j=cpu()
 samples.append([round(100*(1-(j-i)/(t-s)),3),mem()])
r['idle_cpu_pct_mem_MiB']=samples
with tempfile.TemporaryDirectory() as d:
 env=dict(os.environ,WAYLAND_DEBUG='client',QT_QPA_PLATFORM='wayland',HOME=d,XDG_CONFIG_HOME=d+'/.config',XDG_CACHE_HOME=d+'/.cache',XDG_DATA_HOME=d+'/.local/share',XDG_CURRENT_DESKTOP='KDE')
 for name in ['files','settings','graphics','power']:
  args=['/opt/prism68/bin/prismos-files',d] if name=='files' else ['/opt/prism68/bin/prismos-settings','--page',dict(settings='home',graphics='graphicsdriver',power='power')[name]]
  times=[]
  for sample in range(8):
   start=time.monotonic()
   p=sp.Popen(args,env=env,stderr=sp.PIPE,stdout=sp.DEVNULL,start_new_session=True)
   timer=threading.Timer(8,p.kill);timer.start()
   surface=None; attached=False
   try:
    for line in p.stderr:
     if b'get_xdg_surface' in line and not surface:
      hit=re.search(rb'wl_surface[#@](\d+)',line)
      if hit:surface=hit.group(0)+b'.'
     if surface and surface+b'attach(wl_buffer' in line: attached=True
     if attached and surface+b'commit(' in line:
      times.append(round(1000*(time.monotonic()-start),1))
      break
   finally:
    timer.cancel()
    p.terminate();p.wait()
   if len(times)!=sample+1:break
   time.sleep(.35)
  r[name]=times
print(json.dumps(r))
