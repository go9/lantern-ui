var z=Object.defineProperty;var H=(t,e)=>{for(var r in e)z(t,r,{get:e[r],enumerable:!0})};var A={};H(A,{LanternAgentGlide:()=>V,LanternAgentHeight:()=>B,LanternAgentStream:()=>U,LanternAgentTimer:()=>D,calm:()=>f,clock:()=>x,every:()=>w,moveMark:()=>y,onEscape:()=>_,trackHeight:()=>C});var I=()=>typeof(typeof window<"u"&&window.HTMLElement||globalThis.HTMLElement)?.prototype?.showPopover=="function";var G=t=>{try{return t.matches(":popover-open")}catch{return!1}};var m=globalThis.__lanternLayers||={open:[]},P=()=>m.open.filter(t=>t.isConnected&&t.checkVisibility?.()!==!1).at(-1);function T(t){m.open=[...m.open.filter(e=>e!==t&&e.isConnected),t]}function S(t){if(m.open=m.open.filter(e=>e!==t),!(!t||!I()||!G(t)))try{t.hidePopover()}catch{}}var f=()=>window.matchMedia("(prefers-reduced-motion: reduce)").matches,w=(t,e)=>{let r,s=()=>{clearInterval(r),!document.hidden&&(r=setInterval(e,t),e())};return document.addEventListener("visibilitychange",s),s(),()=>{clearInterval(r),document.removeEventListener("visibilitychange",s)}},_=(t,e)=>{let r=s=>{s.key!=="Escape"||s.isComposing||s.defaultPrevented||P()!==t||(s.preventDefault(),e())};return T(t),window.addEventListener("keydown",r,!0),()=>{window.removeEventListener("keydown",r,!0),S(t)}},C=(t,e)=>{let r=()=>t.style.setProperty("--lui-agent-height",`${e.offsetHeight}px`),s=new ResizeObserver(r);return s.observe(e),r(),()=>s.disconnect()},y=(t,e)=>{e&&(t.style.top=`${e.offsetTop}px`,t.style.height=`${e.offsetHeight}px`),t.style.opacity=e?1:0},x=(t,e)=>{if(e==="recording")return x(t,"clock").padStart(5,"0");if(e==="clock"){let i=Math.floor(t/1e3);return`${Math.floor(i/60)}:${String(i%60).padStart(2,"0")}`}let r=Math.floor(t/100),s=`${(r%600/10).toFixed(1)}s`;return r<600?s:`${Math.floor(r/600)}m ${s}`},D={mounted(){this.start()},updated(){this.ms!==this.el.dataset.ms&&this.start()},start(){let{ms:t,down:e,format:r}=this.el.dataset,s=performance.now();this.ms=t,this.stop?.(),this.stop=w(100,()=>{let i=performance.now()-s,n=x(e===void 0?Number(t)+i:Math.max(t-i,0),r);this.el.textContent!==n&&(this.el.textContent=n)})},destroyed(){this.stop?.()}},B={mounted(){this.stop=C(this.el,this.el.firstElementChild)},destroyed(){this.stop?.()}},V={mounted(){this.show=({target:t})=>{let e=t.closest("[data-glide-row]");e&&y(this.el.firstElementChild,e)},this.rest=()=>y(this.el.firstElementChild,this.el.querySelector("[data-glide-row][data-active]")),this.leave=({relatedTarget:t})=>this.el.contains(t)||this.rest(),this.el.addEventListener("pointerover",this.show),this.el.addEventListener("focusin",this.show),this.el.addEventListener("pointerleave",this.rest),this.el.addEventListener("focusout",this.leave),this.rest()},updated(){this.el.matches(":hover, :focus-within")||this.rest()}},N=6,U={mounted(){this.shown=this.el.dataset.streaming===void 0?this.el.dataset.text:"",this.tail=Object.assign(document.createElement("span"),{className:"lui-agent-stream-tail"}),this.caret=Object.assign(document.createElement("span"),{className:"lui-agent-stream-caret"}),this.updated()},updated(){let{text:t}=this.el.dataset;t.startsWith(this.shown)||(this.shown=""),f()&&(this.shown=t),this.paint(),this.shown!==t&&(this.stop||=w(9,()=>this.type()))},type(){let{text:t}=this.el.dataset,e=this.shown.length+2;/[\uD800-\uDBFF]/.test(t[e-1])&&e++,this.shown=t.slice(0,e),this.paint(),this.shown===t&&this.halt()},paint(){let{text:t,streaming:e}=this.el.dataset,r=this.shown!==t,s=r?Math.max(this.shown.length-N,0):this.shown.length;this.tail.textContent=this.shown.slice(s),this.caret.toggleAttribute("data-busy",r||e!==void 0),this.el.replaceChildren(this.shown.slice(0,s),this.tail,this.caret)},halt(){this.stop?.(),this.stop=null},destroyed(){this.halt()}};var W=`
precision highp float;
uniform vec2 u_res;
uniform float u_time;
uniform float u_seed;
uniform vec3 u_bg;
uniform vec3 u_c0;
uniform vec3 u_c1;
uniform vec3 u_c2;
uniform vec3 u_c3;
const int N = 16;
const float CAM = 5.0;
const float FILL = 0.94;
float rnd(float n) { return fract(sin(n * 127.1 + u_seed * 311.7) * 43758.5453); }
vec3 palette(float k) {
  return k < 0.3 ? u_c0 : k < 0.55 ? u_c1 : k < 0.8 ? u_c2 : u_c3;
}
vec3 env(vec3 d) {
  vec3 c = mix(u_bg * 0.86, vec3(1.0), smoothstep(-0.7, 0.75, d.y) * 0.75);
  float box = smoothstep(0.5, 0.0, length((d.xy - vec2(-0.45, 0.62)) * vec2(1.0, 1.7)));
  return c + vec3(box) * 0.35;
}
vec4 ball(float i, float t) {
  float r = mix(0.08, 0.3, pow(rnd(i * 1.7), 1.5));
  float reach = (0.96 - r) * pow(rnd(i * 2.3), 0.45);
  float el = (rnd(i * 3.1) * 2.0 - 1.0) * 1.3;
  float az = rnd(i * 4.7) * 6.2832 + t * (0.25 + 0.45 * (1.0 - reach));
  vec3 c = reach * vec3(cos(el) * cos(az), sin(el) * 0.9, cos(el) * sin(az));
  float tilt = -0.45;
  c.yz = vec2(c.y * cos(tilt) - c.z * sin(tilt), c.y * sin(tilt) + c.z * cos(tilt));
  return vec4(c, r);
}
vec3 trace(vec3 ro, vec3 rd, float t) {
  vec3 T = vec3(1.0);
  vec3 rim = vec3(0.0);
  vec3 glow = vec3(0.0);
  for (int k = 0; k < N; k++) {
    float i = float(k);
    vec4 b = ball(i, t);
    vec3 v = b.xyz - ro;
    float tca = dot(v, rd);
    if (tca < 0.0) continue;
    float d = sqrt(max(dot(v, v) - tca * tca, 0.0));
    float soft = 0.003 + 0.03 * max(0.0, -b.z - 0.35);
    if (d > b.w + soft) continue;
    float cov = smoothstep(b.w + soft, b.w - soft, d);
    vec3 col = palette(rnd(i * 5.3));
    float chord = 2.0 * sqrt(max(b.w * b.w - d * d, 0.0));
    vec3 absorb = pow(max(col, vec3(0.03)), vec3(2.0 * chord / (0.3 + b.w)));
    T *= mix(vec3(1.0), absorb, cov);
    glow += col * (1.0 - absorb) * 0.32 * cov;
    float edge = exp(-pow((b.w - d) / (0.035 * b.w + soft + 0.0015), 2.0));
    rim += mix(col, vec3(1.0), 0.7) * edge * 0.18 * cov;
    vec3 q = ro + rd * (tca - sqrt(max(b.w * b.w - d * d, 0.0)));
    vec3 nb = normalize(q - b.xyz);
    float fb = pow(1.0 - abs(dot(nb, -rd)), 3.0);
    vec3 Lb = normalize(vec3(-0.5, 0.65, 0.6));
    rim += (env(reflect(rd, nb)) * fb * 0.32 + vec3(pow(max(dot(reflect(rd, nb), Lb), 0.0), 70.0)) * 0.45) * cov * T;
  }
  float tb = -dot(ro, rd) + sqrt(max(dot(ro, rd) * dot(ro, rd) - dot(ro, ro) + 1.0, 0.0));
  vec3 pb = ro + rd * tb;
  vec3 out_ = refract(rd, -normalize(pb), 1.8);
  if (dot(out_, out_) < 0.5) out_ = reflect(rd, -normalize(pb));
  vec3 behind = mix(u_bg, env(out_), 0.45);
  return behind * T + glow * T + rim;
}
void main() {
  vec2 uv = (gl_FragCoord.xy - 0.5 * u_res) / (0.5 * u_res.y);
  float screenR = CAM / sqrt(CAM * CAM - 1.0);
  vec2 p = uv * (screenR / FILL);
  float px = 2.0 / u_res.y * (screenR / FILL);
  float alpha = smoothstep(screenR + px, screenR - px, length(p));
  if (alpha <= 0.0) { gl_FragColor = vec4(0.0); return; }
  vec3 ro = vec3(0.0, 0.0, CAM);
  vec2 pc = p * min(1.0, screenR * 0.999 / max(length(p), 1e-5));
  vec3 rd = normalize(vec3(pc, 0.0) - ro);
  float b = dot(ro, rd);
  float th = -b - sqrt(max(b * b - dot(ro, ro) + 1.0, 0.0));
  vec3 p1 = ro + rd * th;
  vec3 n = normalize(p1);
  float facing = max(dot(-rd, n), 0.0);
  vec3 col;
  vec3 rR = refract(rd, n, 1.0 / 1.77);
  vec3 rG = refract(rd, n, 1.0 / 1.8);
  vec3 rB = refract(rd, n, 1.0 / 1.83);
  col.r = trace(p1, rR, u_time).r;
  col.g = trace(p1, rG, u_time).g;
  col.b = trace(p1, rB, u_time).b;
  vec3 refl = env(reflect(rd, n));
  float fres = 0.04 + 0.96 * pow(1.0 - facing, 5.0);
  col = mix(col, refl, fres);
  col += vec3(1.0) * pow(1.0 - facing, 4.0) * 0.55;
  vec3 L = normalize(vec3(-0.5, 0.65, 0.6));
  col += vec3(1.0) * pow(max(dot(reflect(rd, n), L), 0.0), 220.0) * 0.6;
  gl_FragColor = vec4(clamp(col, 0.0, 1.0) * alpha, alpha);
}
`,Y="attribute vec2 a_pos; void main() { gl_Position = vec4(a_pos, 0.0, 1.0); }",L=null,j=()=>{let t=document.createElement("canvas"),e=t.getContext("webgl",{premultipliedAlpha:!0,preserveDrawingBuffer:!0,antialias:!1});if(!e)return!1;let r=e.createProgram();for(let[n,l]of[[e.VERTEX_SHADER,Y],[e.FRAGMENT_SHADER,W]]){let c=e.createShader(n);e.shaderSource(c,l),e.compileShader(c),e.attachShader(r,c)}if(e.linkProgram(r),!e.getProgramParameter(r,e.LINK_STATUS))return!1;e.useProgram(r),e.bindBuffer(e.ARRAY_BUFFER,e.createBuffer()),e.bufferData(e.ARRAY_BUFFER,new Float32Array([-1,-1,3,-1,-1,3]),e.STATIC_DRAW);let s=e.getAttribLocation(r,"a_pos");e.enableVertexAttribArray(s),e.vertexAttribPointer(s,2,e.FLOAT,!1,0,0);let i=n=>e.getUniformLocation(r,n);return({canvas:n,seed:l,colors:c,time:h})=>{let a=n.width;Math.min(t.width,t.height)<a&&(t.width=t.height=a),e.viewport(0,0,a,a),e.clearColor(0,0,0,0),e.clear(e.COLOR_BUFFER_BIT),e.uniform2f(i("u_res"),a,a),e.uniform1f(i("u_time"),h),e.uniform1f(i("u_seed"),l),["u_bg","u_c0","u_c1","u_c2","u_c3"].forEach((g,o)=>e.uniform3fv(i(g),c.slice(o*3,o*3+3))),e.drawArrays(e.TRIANGLES,0,3);let u=n.getContext("2d");u.clearRect(0,0,a,a),u.drawImage(t,0,t.height-a,a,a,0,0,a,a),n.className="drawn"}},v=new Set,R=0,k=0,O=t=>{let e=Math.min((t-k)/1e3,.1);k=t;for(let r of v)r.time+=e*r.speed,r.visible&&(r.speed||r.dirty)&&L(r),r.dirty=!1;R=v.size&&requestAnimationFrame(O)},M={mounted(){if(L??=j(),!L)return;let t=this.el.querySelector("canvas");this.marble={canvas:t,visible:!1},this.updated(),this.marble.time=this.marble.seed*40,this.observer=new IntersectionObserver(([e])=>{this.marble.visible=e.isIntersecting,this.updated()}),this.observer.observe(t),v.add(this.marble),R||=requestAnimationFrame(O)},updated(){if(!this.marble)return;let{seed:t,colors:e,state:r}=this.el.dataset,{canvas:s}=this.marble,i=Math.round(this.el.offsetWidth*Math.min(window.devicePixelRatio||1,2));i&&i!==s.width&&(s.width=s.height=i),Object.assign(this.marble,{seed:Number(t),colors:e.split(" ").map(Number),speed:f()?0:r==="working"?3.2:1,dirty:!0})},destroyed(){this.observer?.disconnect(),v.delete(this.marble)}};var q={mounted(){let t=this.el;t.addEventListener("click",({target:e,clientX:r,clientY:s})=>{let i=e.closest("[data-part]")?.dataset.part,{left:n,right:l,top:c,bottom:h}=t.getBoundingClientRect();i==="open"?(t.setAttribute("role","dialog"),t.showModal(),this.release=_(t,()=>t.close())):(i==="close"||e===t&&(r<n||r>l||s<c||s>h))&&t.close()}),t.addEventListener("close",()=>{t.setAttribute("role","group"),this.release()}),this.observer=new ResizeObserver(()=>t.open&&!t.checkVisibility()&&t.close()),this.observer.observe(t)},destroyed(){this.observer.disconnect(),this.release?.()}};var b=180,E="cubic-bezier(0.2, 0, 0, 1)",F={mounted(){this.list=this.el.querySelector("[data-part=list]"),this.el.addEventListener("click",t=>this.click(t)),this.el.addEventListener("keydown",t=>this.key(t)),this.list?.addEventListener("input",()=>this.label()),this.list?.addEventListener("pointerdown",t=>this.grab(t)),this.list?.addEventListener("pointermove",t=>this.drag(t)),this.list?.addEventListener("pointerup",t=>this.drop(t)),this.list?.addEventListener("pointercancel",t=>this.drop(t))},updated(){this.el.dataset.state!=="done"&&this.el.removeAttribute("data-open"),this.el.dataset.state!=="proposed"&&this.el.removeAttribute("data-editing")},destroyed(){clearTimeout(this.held?.settle)},editing(){return this.el.hasAttribute("data-editing")},click({target:t}){let e=t.closest("[data-part]");switch(e?.dataset.part){case"open":case"fold":{let r=this.el.toggleAttribute("data-open");this.el.querySelector(`[data-part=${r?"fold":"open"}]`)?.focus();break}case"edit":return this.editing()?this.finish():this.edit();case"run":return this.editing()&&this.finish();case"add":return this.add();case"remove":return this.remove(e.closest("li"))}},key(t){if(!this.editing())return;let e=t.target.closest("li"),r=s=>{t.preventDefault(),t.stopPropagation(),s()};t.key==="Escape"?r(()=>this.finish()):t.target.matches("input")?t.key==="Enter"&&!t.isComposing?r(()=>t.target.value.trim()&&this.add(e)):t.key==="Backspace"&&!t.target.value&&r(()=>this.remove(e)):t.target.dataset.part==="grip"&&/^Arrow(Up|Down)$/.test(t.key)&&r(()=>this.nudge(e,t.key==="ArrowUp"?-1:1))},rows(){return[...this.list.children].slice(1).filter(t=>!t.hasAttribute("data-leaving"))},row(t,e){let r=this.list.firstElementChild.cloneNode(!0);return r.hidden=!1,t&&(r.dataset.id=t),r.querySelector("input").value=e,r},edit(){let t=[...this.el.querySelectorAll(".lui-agent-plan-steps > li")];this.list.replaceChildren(this.list.firstElementChild,...t.map(e=>this.row(e.dataset.id,e.querySelector("[data-part=title]").textContent.trim()))),this.label(),this.el.toggleAttribute("data-editing",!0)},finish(){this.land();let t=this.rows().map(s=>({id:s.dataset.id??null,title:s.querySelector("input").value.trim()})).filter(({title:s})=>s),e=()=>this.el.removeAttribute("data-editing");if(!t.length)return e();let r=this.el.getAttribute("phx-target");r?this.pushEventTo(r,this.el.dataset.onEdit,{steps:t},e):this.pushEvent(this.el.dataset.onEdit,{steps:t},e)},label(){let t=this.rows();t.forEach((e,r)=>{let{value:s}=e.querySelector("input");for(let i of e.children)i.dataset.name??=i.ariaLabel??i.getAttribute("aria-label"),i.setAttribute("aria-label",`${i.dataset.name} ${r+1}${i.matches("button")&&s?`: ${s}`:""}`);e.lastElementChild.disabled=t.length===1})},fold(t,e,r){if(f())return r?.();let s=[{height:"0px",opacity:0,overflow:"clip"},{height:`${t.offsetHeight}px`,opacity:1,overflow:"clip"}],i=t.animate(e?s:s.reverse(),{duration:b,easing:E,fill:e?"none":"forwards"});r&&(i.onfinish=r)},add(t){this.land();let e=this.row(null,"");t?t.after(e):this.list.append(e),this.label(),this.fold(e,!0),e.querySelector("input").focus({preventScroll:!0})},remove(t){this.land();let e=this.rows(),r=e.indexOf(t);r<0||e.length===1||(t.setAttribute("data-leaving",""),(e[r-1]??e[r+1]).querySelector("input").focus({preventScroll:!0}),this.label(),this.fold(t,!1,()=>t.remove()))},move(t,e){let r=this.rows();e>r.indexOf(t)?r[e].after(t):r[e].before(t),this.label()},nudge(t,e){this.land();let r=this.rows(),s=r.indexOf(t)+e;r[s]&&(this.move(t,s),t.firstElementChild.focus({preventScroll:!0}),this.el.querySelector("[data-part=moved]").textContent=`${t.querySelector("input").value} ${s+1}/${r.length}`)},grab(t){let e=t.target.closest("[data-part=grip]");if(!e||t.button!==0||this.held&&!this.held.settle)return;this.land(),e.setPointerCapture(t.pointerId);let r=e.closest("li"),s=this.rows(),i=s.indexOf(r);this.held={pointer:t.pointerId,row:r,rows:s,from:i,to:i,y:t.clientY}},offset({row:t,rows:e,from:r},s){let{offsetTop:i,offsetHeight:n}=e[s];return s>r?i+n-t.offsetTop-t.offsetHeight:i-t.offsetTop},drag(t){let e=this.held;if(e?.pointer!==t.pointerId||e.settle)return;let{row:r,rows:s,from:i}=e,n=(t.clientY-e.y)/(r.getBoundingClientRect().height/r.offsetHeight||1);if(!r.hasAttribute("data-dragging")){if(Math.abs(n)<4)return;r.setAttribute("data-dragging","");for(let o of s)o!==r&&(o.style.transition=f()?"none":`translate ${b}ms ${E}`)}let l=this.offset(e,0),c=this.offset(e,s.length-1),h=r.offsetTop+r.offsetHeight/2+Math.min(c,Math.max(l,n)),a=o=>o*14/(o+40);n<l?n=l-a(l-n):n>c&&(n=c+a(n-c)),r.style.translate=`0 ${n}px`;let u=(o,d)=>{let p=o.offsetTop+o.offsetHeight/2;return d<i?h<=p:d>i&&h>=p},g=s.findIndex((o,d)=>d<i&&u(o,d));e.to=g>=0?g:i+s.filter((o,d)=>d>i&&u(o,d)).length,s.forEach((o,d)=>{if(o===r)return;let p=d>i&&d<=e.to?-1:d<i&&d>=e.to?1:0;o.style.translate=p?`0 ${p*r.offsetHeight}px`:""})},drop(t){let e=this.held;if(!(e?.pointer!==t.pointerId||e.settle)){if(f()||!e.row.hasAttribute("data-dragging"))return this.land();e.row.style.transition=`translate ${b}ms ${E}`,e.row.style.translate=`0 ${this.offset(e,e.to)}px`,e.settle=setTimeout(()=>this.land(),b)}},land(){let t=this.held;if(t){clearTimeout(t.settle),this.held=null,t.to!==t.from&&this.move(t.row,t.to);for(let e of t.rows)e.style.transition=e.style.translate="",e.removeAttribute("data-dragging")}}};var $={mounted(){let[t,e]=this.el.children,r=()=>{if(e.matches(":popover-open"))return;e.showPopover();let{left:n,top:l,bottom:c}=t.getBoundingClientRect(),h=c+6+e.offsetHeight<=innerHeight-12;Object.assign(e.style,{left:`${Math.max(12,Math.min(n,innerWidth-e.offsetWidth-12))}px`,top:`${h?c+6:Math.max(12,l-6-e.offsetHeight)}px`,transformOrigin:h?"top left":"bottom left"})},s=()=>e.hidePopover(),i=n=>({pointerType:l})=>l!=="touch"&&n();this.el.addEventListener("pointerenter",i(r)),this.el.addEventListener("pointerleave",i(s)),t.addEventListener("focus",r),t.addEventListener("blur",s),t.addEventListener("click",r),e.addEventListener("toggle",({newState:n})=>t.setAttribute("aria-expanded",n==="open"))}};var{LanternAgentTimer:X,LanternAgentHeight:K,LanternAgentGlide:J,LanternAgentStream:Q}=A;var ut={LanternAgentTimer:X,LanternAgentHeight:K,LanternAgentGlide:J,LanternAgentStream:Q,LanternAgentAvatar:M,LanternAgentScreen:q,LanternAgentTaskPlan:F,LanternAgentToolFile:$};export{ut as default,A as parts};
