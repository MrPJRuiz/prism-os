"""Artwork shared by Plymouth and the greeter. Time is in seconds."""

import math


def artwork(t):
    s = math.sin
    c = math.cos
    q = math.pi * t / 2
    up = (1 - c(q)) ** 4 / 16
    nod = 2 * s(3 * q) - 9 * up

    def tap(k):
        return (1 - up) * max(0, s(q * 9 + k)) ** 3

    svg = f"""<g stroke-linejoin="round" stroke-linecap="round">
 <defs>
 <linearGradient id="fabric" x1="0" y1="0" x2="0.85" y2="0.65"><stop stop-color="#9672e5"/><stop offset=".32" stop-color="#41356e"/><stop offset=".7" stop-color="#1a1734"/><stop offset="1" stop-color="#0c0c18"/></linearGradient>
 <linearGradient id="edge"><stop stop-color="#86ecff"/><stop offset=".48" stop-color="#b390ff"/><stop offset="1" stop-color="#532d89"/></linearGradient>
 <linearGradient id="lid" x1="0" y1="0" x2=".8" y2="1"><stop stop-color="#423969"/><stop offset=".47" stop-color="#211e39"/><stop offset="1" stop-color="#131325"/></linearGradient>
 <linearGradient id="desk"><stop stop-color="#000"/><stop offset=".4" stop-color="#86cfff"/><stop offset=".75" stop-color="#9667f8"/><stop offset="1" stop-color="#000"/></linearGradient>
 </defs>
 <path d="M22 279H382" stroke="url(#desk)" stroke-width="2"/>
 <g transform="translate(0 {2*s(q)})">
 <path d="M96 256L118 193Q121 178 151 163L190 143L250 139L299 175Q319 183 319 219L328 255L310 273H120Z" fill="url(#fabric)" stroke="url(#edge)" stroke-width="2.4"/>
 <path d="M132 197L151 163L185 158L235 194L201 230L160 189L136 232L154 185ZM237 189L294 176L268 212L253 254L214 267Z" fill="#0a0914"/>
 <path d="M152 147Q139 175 189 203L216 223L271 169L295 150L257 110Z" fill="url(#fabric)" stroke="#795baa" stroke-width="2"/>
 <path d="M269 138L284 150L255 162L216 211L240 154Z" fill="#09091a"/>
 <path d="M259 155L219 202L255 147Z" fill="#8354ad"/>
 <g transform="rotate({nod} 214 170) translate(0 {-5*up})">
 <path d="M136 123L124 111Q116 88 136 65Q161 34 194 24Q208 18 224 26L252 42L279 108L264 145L217 198L175 181Z" fill="url(#fabric)" stroke="url(#edge)" stroke-width="3"/>
 <path d="M124 102Q117 66 191 26L212 23L170 50L158 69L201 46L153 86Z" fill="#a68bea" opacity=".47"/>
 <path d="M211 24L251 43L274 108L248 143L249 85L231 51L258 83L244 47Z" fill="#100e23"/>
 <path d="M203 33Q236 59 241 121L222 76L228 91L201 58L221 70Z" fill="#282142"/>
 <path d="M124 111Q134 61 183 83Q220 95 236 128L216 194L161 166Z" fill="#100e20" stroke="#9383ce" stroke-width="2"/>
 <path d="M130 112Q145 72 186 95Q226 114 227 132L215 186L165 161Z" fill="#02030b" stroke="#504680" stroke-width="2"/>
 <path d="M126 109Q138 64 186 85Q218 101 233 124" fill="none" stroke="#d1c9ff" stroke-width="3"/>
 <path d="M132 116L166 161L208 184" fill="none" stroke="#75bfff" stroke-width="2.5"/>
 <g transform="translate({4*up} {-4*up}) rotate(15 178 131)" fill="none" stroke="#80efff" stroke-width="6">
 <path d="M156 119L171 130L156 141"/><path d="M181 141H200" opacity="{.07+.93*min(1,max(0,4*c(q*4)+.5))}"/></g></g>
 <path d="M206 198L202 237M232 194L230 223" stroke="#9f91e0" stroke-width="2"/>
 <path d="M202 233V241M230 221V228" stroke="#a4dfff" stroke-width="3"/>
 </g>
 <path d="M307 197Q326 221 319 251Q316 271 282 272L226 265L223 230L260 220L278 192L301 180Z" fill="url(#fabric)" stroke="#65539f" stroke-width="2"/>
 <path d="M283 190L265 219L308 214L277 209ZM250 227L293 238L268 237L287 257L250 246L255 268L239 251Z" fill="#070614"/>
 <path d="M256 222L276 195M240 232L271 239" stroke="#a08ad9" stroke-width="2"/>
 """
    for j in range(2):
        svg += f'<g transform="translate({-51+51*j} {tap(j*math.pi)*6-3})"><path d="M240 232L214 232L187 241L171 256L180 261L195 250L226 257L245 257Z" fill="#221f3a" stroke="#8e96e0" stroke-width="2"/>'
        for i in range(3):
            svg += f'<path transform="translate({i*9} {i*1.4+tap(i+j*math.pi)*3})" d="M200 244L193 246L182 257L185 261L197 252L205 252" stroke="#ada5f1" stroke-width="2" fill="#15152a"/>'
        svg += "</g>"
    svg += f"""
 <path d="M67 261H277L266 273H84Z" fill="#363552" stroke="#b3cbff" stroke-width="2"/>
 <path d="M76 268L45 172Q43 165 51 165H164Q173 165 175 172L204 268Z" fill="url(#lid)" stroke="url(#edge)" stroke-width="3"/>
 <path d="M50 168L161 168Q169 168 171 175L200 265" fill="none" stroke="#bdefff" stroke-width="2"/>
 <path d="M103 205L121 215L110 225M132 225H148" fill="none" stroke="#94dfff" stroke-width="5"/>
 <path d="M351 239Q378 232 369 255Q366 262 351 261" stroke="#74569f" stroke-width="6" fill="none"/>
 <path d="M312 231H356L353 270Q352 278 335 277Q317 277 316 272Z" fill="url(#lid)" stroke="#9772cf" stroke-width="2"/>
 <ellipse cx="334" cy="231" rx="22" ry="4" fill="#070717" stroke="#c4afff" stroke-width="2"/>
 <path d="M327 249L333 254L327 259M336 259H342" fill="none" stroke="#b59cff" stroke-width="2"/>
 """
    for i in range(3):
        a = (t / 2 + i / 3) % 1
        x = 332 + 6 * s(2 * q + i * 2)
        y = 229 - 52 * a
        svg += f'<path d="M{x} {y}q10 -9 2 -17t2 -16" fill="none" stroke="#d7c2ff" opacity="{.52*math.sin(math.pi*a)}" stroke-width="{2+3*a}"/>'
    return svg + "</g>"
