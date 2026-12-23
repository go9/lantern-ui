var M=Object.defineProperty;var q=(t,e)=>{for(var s in e)M(t,s,{get:e[s],enumerable:!0})};var x={};q(x,{LanternAgentGlide:()=>I,LanternAgentHeight:()=>z,LanternAgentStream:()=>G,LanternAgentTimer:()=>F,calm:()=>f,clock:()=>L,every:()=>w,moveMark:()=>b,trackHeight:()=>E});var f=()=>window.matchMedia("(prefers-reduced-motion: reduce)").matches,w=(t,e)=>{let s,i=()=>{clearInterval(s),!document.hidden&&(s=setInterval(e,t),e())};return document.addEventListener("visibilitychange",i),i(),()=>{clearInterval(s),document.removeEventListener("visibilitychange",i)}},E=(t,e)=>{let s=()=>t.style.setProperty("--lui-agent-height",`${e.offsetHeight}px`),i=new ResizeObserver(s);return i.observe(e),s(),()=>i.disconnect()},b=(t,e)=>{e&&(t.style.top=`${e.offsetTop}px`,t.style.height=`${e.offsetHeight}px`),t.style.opacity=e?1:0},L=(t,e)=>{if(e==="clock"){let r=Math.floor(t/1e3);return`${Math.floor(r/60)}:${String(r%60).padStart(2,"0")}`}let s=Math.floor(t/100),i=`${(s%600/10).toFixed(1)}s`;return s<600?i:`${Math.floor(s/600)}m ${i}`},F={mounted(){this.start()},updated(){this.ms!==this.el.dataset.ms&&this.start()},start(){let{ms:t,down:e,format:s}=this.el.dataset,i=performance.now();this.ms=t,this.stop?.(),this.stop=w(100,()=>{let r=performance.now()-i,o=L(e===void 0?Number(t)+r:Math.max(t-r,0),s);this.el.textContent!==o&&(this.el.textContent=o)})},destroyed(){this.stop?.()}},z={mounted(){this.stop=E(this.el,this.el.firstElementChild)},destroyed(){this.stop?.()}},I={mounted(){this.show=({target:t})=>{let e=t.closest("[data-glide-row]");e&&b(this.el.firstElementChild,e)},this.rest=()=>b(this.el.firstElementChild,this.el.querySelector("[data-glide-row][data-active]")),this.leave=({relatedTarget:t})=>this.el.contains(t)||this.rest(),this.el.addEventListener("pointerover",this.show),this.el.addEventListener("focusin",this.show),this.el.addEventListener("pointerleave",this.rest),this.el.addEventListener("focusout",this.leave),this.rest()},updated(){this.el.matches(":hover, :focus-within")||this.rest()}},P=6,G={mounted(){this.shown=this.el.dataset.streaming===void 0?this.el.dataset.text:"",this.tail=Object.assign(document.createElement("span"),{className:"lui-agent-stream-tail"}),this.caret=Object.assign(document.createElement("span"),{className:"lui-agent-stream-caret"}),this.updated()},updated(){let{text:t}=this.el.dataset;t.startsWith(this.shown)||(this.shown=""),f()&&(this.shown=t),this.paint(),this.shown!==t&&(this.stop||=w(9,()=>this.type()))},type(){let{text:t}=this.el.dataset,e=this.shown.length+2;/[\uD800-\uDBFF]/.test(t[e-1])&&e++,this.shown=t.slice(0,e),this.paint(),this.shown===t&&this.halt()},paint(){let{text:t,streaming:e}=this.el.dataset,s=this.shown!==t,i=s?Math.max(this.shown.length-P,0):this.shown.length;this.tail.textContent=this.shown.slice(i),this.caret.toggleAttribute("data-busy",s||e!==void 0),this.el.replaceChildren(this.shown.slice(0,i),this.tail,this.caret)},halt(){this.stop?.(),this.stop=null},destroyed(){this.halt()}};var H=`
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
`,D="attribute vec2 a_pos; void main() { gl_Position = vec4(a_pos, 0.0, 1.0); }",A=null,B=()=>{let t=document.createElement("canvas"),e=t.getContext("webgl",{premultipliedAlpha:!0,preserveDrawingBuffer:!0,antialias:!1});if(!e)return!1;let s=e.createProgram();for(let[o,c]of[[e.VERTEX_SHADER,D],[e.FRAGMENT_SHADER,H]]){let l=e.createShader(o);e.shaderSource(l,c),e.compileShader(l),e.attachShader(s,l)}if(e.linkProgram(s),!e.getProgramParameter(s,e.LINK_STATUS))return!1;e.useProgram(s),e.bindBuffer(e.ARRAY_BUFFER,e.createBuffer()),e.bufferData(e.ARRAY_BUFFER,new Float32Array([-1,-1,3,-1,-1,3]),e.STATIC_DRAW);let i=e.getAttribLocation(s,"a_pos");e.enableVertexAttribArray(i),e.vertexAttribPointer(i,2,e.FLOAT,!1,0,0);let r=o=>e.getUniformLocation(s,o);return({canvas:o,seed:c,colors:l,time:h})=>{let a=o.width;Math.min(t.width,t.height)<a&&(t.width=t.height=a),e.viewport(0,0,a,a),e.clearColor(0,0,0,0),e.clear(e.COLOR_BUFFER_BIT),e.uniform2f(r("u_res"),a,a),e.uniform1f(r("u_time"),h),e.uniform1f(r("u_seed"),c),["u_bg","u_c0","u_c1","u_c2","u_c3"].forEach((m,n)=>e.uniform3fv(r(m),l.slice(n*3,n*3+3))),e.drawArrays(e.TRIANGLES,0,3);let u=o.getContext("2d");u.clearRect(0,0,a,a),u.drawImage(t,0,t.height-a,a,a,0,0,a,a),o.className="drawn"}},v=new Set,S=0,_=0,T=t=>{let e=Math.min((t-_)/1e3,.1);_=t;for(let s of v)s.time+=e*s.speed,s.visible&&(s.speed||s.dirty)&&A(s),s.dirty=!1;S=v.size&&requestAnimationFrame(T)},C={mounted(){if(A??=B(),!A)return;let t=this.el.querySelector("canvas");t.width=t.height=Math.round(this.el.offsetWidth*Math.min(window.devicePixelRatio||1,2)),this.marble={canvas:t,visible:!0},this.updated(),this.marble.time=this.marble.seed*40,this.observer=new IntersectionObserver(([e])=>{this.marble.visible=e.isIntersecting,this.marble.dirty=!0}),this.observer.observe(t),v.add(this.marble),S||=requestAnimationFrame(T)},updated(){if(!this.marble)return;let{seed:t,colors:e,state:s}=this.el.dataset;Object.assign(this.marble,{seed:Number(t),colors:e.split(" ").map(Number),speed:f()?0:s==="working"?3.2:1,dirty:!0})},destroyed(){this.observer?.disconnect(),v.delete(this.marble)}};var k={mounted(){let t=this.el;t.addEventListener("click",({target:e,clientX:s,clientY:i})=>{let r=e.closest("[data-part]")?.dataset.part,{left:o,right:c,top:l,bottom:h}=t.getBoundingClientRect();r==="open"?(t.setAttribute("role","dialog"),t.showModal()):(r==="close"||e===t&&(s<o||s>c||i<l||i>h))&&t.close()}),t.addEventListener("close",()=>t.setAttribute("role","group"))}};var g=180,y="cubic-bezier(0.2, 0, 0, 1)",R={mounted(){this.list=this.el.querySelector("[data-part=list]"),this.el.addEventListener("click",t=>this.click(t)),this.el.addEventListener("keydown",t=>this.key(t)),this.list?.addEventListener("input",()=>this.label()),this.list?.addEventListener("pointerdown",t=>this.grab(t)),this.list?.addEventListener("pointermove",t=>this.drag(t)),this.list?.addEventListener("pointerup",t=>this.drop(t)),this.list?.addEventListener("pointercancel",t=>this.drop(t))},updated(){this.el.dataset.state!=="done"&&this.el.removeAttribute("data-open"),this.el.dataset.state!=="proposed"&&this.el.removeAttribute("data-editing")},destroyed(){clearTimeout(this.held?.settle)},editing(){return this.el.hasAttribute("data-editing")},click({target:t}){let e=t.closest("[data-part]");switch(e?.dataset.part){case"open":case"fold":{let s=this.el.toggleAttribute("data-open");this.el.querySelector(`[data-part=${s?"fold":"open"}]`)?.focus();break}case"edit":return this.editing()?this.finish():this.edit();case"run":return this.editing()&&this.finish();case"add":return this.add();case"remove":return this.remove(e.closest("li"))}},key(t){if(!this.editing())return;let e=t.target.closest("li"),s=i=>{t.preventDefault(),t.stopPropagation(),i()};t.key==="Escape"?s(()=>this.finish()):t.target.matches("input")?t.key==="Enter"&&!t.isComposing?s(()=>t.target.value.trim()&&this.add(e)):t.key==="Backspace"&&!t.target.value&&s(()=>this.remove(e)):t.target.dataset.part==="grip"&&/^Arrow(Up|Down)$/.test(t.key)&&s(()=>this.nudge(e,t.key==="ArrowUp"?-1:1))},rows(){return[...this.list.children].slice(1).filter(t=>!t.hasAttribute("data-leaving"))},row(t,e){let s=this.list.firstElementChild.cloneNode(!0);return s.hidden=!1,t&&(s.dataset.id=t),s.querySelector("input").value=e,s},edit(){let t=[...this.el.querySelectorAll(".lui-agent-plan-steps > li")];this.list.replaceChildren(this.list.firstElementChild,...t.map(e=>this.row(e.dataset.id,e.querySelector("[data-part=title]").textContent.trim()))),this.label(),this.el.toggleAttribute("data-editing",!0)},finish(){this.land();let t=this.rows().map(i=>({id:i.dataset.id??null,title:i.querySelector("input").value.trim()})).filter(({title:i})=>i),e=()=>this.el.removeAttribute("data-editing");if(!t.length)return e();let s=this.el.getAttribute("phx-target");s?this.pushEventTo(s,this.el.dataset.onEdit,{steps:t},e):this.pushEvent(this.el.dataset.onEdit,{steps:t},e)},label(){let t=this.rows();t.forEach((e,s)=>{let{value:i}=e.querySelector("input");for(let r of e.children)r.dataset.name??=r.ariaLabel??r.getAttribute("aria-label"),r.setAttribute("aria-label",`${r.dataset.name} ${s+1}${r.matches("button")&&i?`: ${i}`:""}`);e.lastElementChild.disabled=t.length===1})},fold(t,e,s){if(f())return s?.();let i=[{height:"0px",opacity:0,overflow:"clip"},{height:`${t.offsetHeight}px`,opacity:1,overflow:"clip"}],r=t.animate(e?i:i.reverse(),{duration:g,easing:y,fill:e?"none":"forwards"});s&&(r.onfinish=s)},add(t){this.land();let e=this.row(null,"");t?t.after(e):this.list.append(e),this.label(),this.fold(e,!0),e.querySelector("input").focus({preventScroll:!0})},remove(t){this.land();let e=this.rows(),s=e.indexOf(t);s<0||e.length===1||(t.setAttribute("data-leaving",""),(e[s-1]??e[s+1]).querySelector("input").focus({preventScroll:!0}),this.label(),this.fold(t,!1,()=>t.remove()))},move(t,e){let s=this.rows();e>s.indexOf(t)?s[e].after(t):s[e].before(t),this.label()},nudge(t,e){this.land();let s=this.rows(),i=s.indexOf(t)+e;s[i]&&(this.move(t,i),t.firstElementChild.focus({preventScroll:!0}),this.el.querySelector("[data-part=moved]").textContent=`${t.querySelector("input").value} ${i+1}/${s.length}`)},grab(t){let e=t.target.closest("[data-part=grip]");if(!e||t.button!==0||this.held&&!this.held.settle)return;this.land(),e.setPointerCapture(t.pointerId);let s=e.closest("li"),i=this.rows(),r=i.indexOf(s);this.held={pointer:t.pointerId,row:s,rows:i,from:r,to:r,y:t.clientY}},offset({row:t,rows:e,from:s},i){let{offsetTop:r,offsetHeight:o}=e[i];return i>s?r+o-t.offsetTop-t.offsetHeight:r-t.offsetTop},drag(t){let e=this.held;if(e?.pointer!==t.pointerId||e.settle)return;let{row:s,rows:i,from:r}=e,o=(t.clientY-e.y)/(s.getBoundingClientRect().height/s.offsetHeight||1);if(!s.hasAttribute("data-dragging")){if(Math.abs(o)<4)return;s.setAttribute("data-dragging","");for(let n of i)n!==s&&(n.style.transition=f()?"none":`translate ${g}ms ${y}`)}let c=this.offset(e,0),l=this.offset(e,i.length-1),h=s.offsetTop+s.offsetHeight/2+Math.min(l,Math.max(c,o)),a=n=>n*14/(n+40);o<c?o=c-a(c-o):o>l&&(o=l+a(o-l)),s.style.translate=`0 ${o}px`;let u=(n,d)=>{let p=n.offsetTop+n.offsetHeight/2;return d<r?h<=p:d>r&&h>=p},m=i.findIndex((n,d)=>d<r&&u(n,d));e.to=m>=0?m:r+i.filter((n,d)=>d>r&&u(n,d)).length,i.forEach((n,d)=>{if(n===s)return;let p=d>r&&d<=e.to?-1:d<r&&d>=e.to?1:0;n.style.translate=p?`0 ${p*s.offsetHeight}px`:""})},drop(t){let e=this.held;if(!(e?.pointer!==t.pointerId||e.settle)){if(f()||!e.row.hasAttribute("data-dragging"))return this.land();e.row.style.transition=`translate ${g}ms ${y}`,e.row.style.translate=`0 ${this.offset(e,e.to)}px`,e.settle=setTimeout(()=>this.land(),g)}},land(){let t=this.held;if(t){clearTimeout(t.settle),this.held=null,t.to!==t.from&&this.move(t.row,t.to);for(let e of t.rows)e.style.transition=e.style.translate="",e.removeAttribute("data-dragging")}}};var $={mounted(){let[t,e]=this.el.children,s=()=>{if(e.matches(":popover-open"))return;e.showPopover();let{left:o,top:c,bottom:l}=t.getBoundingClientRect(),h=l+6+e.offsetHeight<=innerHeight-12;Object.assign(e.style,{left:`${Math.max(12,Math.min(o,innerWidth-e.offsetWidth-12))}px`,top:`${h?l+6:Math.max(12,c-6-e.offsetHeight)}px`,transformOrigin:h?"top left":"bottom left"})},i=()=>e.hidePopover(),r=o=>({pointerType:c})=>c!=="touch"&&o();this.el.addEventListener("pointerenter",r(s)),this.el.addEventListener("pointerleave",r(i)),t.addEventListener("focus",s),t.addEventListener("blur",i),t.addEventListener("click",s),e.addEventListener("toggle",({newState:o})=>t.setAttribute("aria-expanded",o==="open"))}};var{LanternAgentTimer:O,LanternAgentHeight:N,LanternAgentGlide:U,LanternAgentStream:W}=x;var it={LanternAgentTimer:O,LanternAgentHeight:N,LanternAgentGlide:U,LanternAgentStream:W,LanternAgentAvatar:C,LanternAgentScreen:k,LanternAgentTaskPlan:R,LanternAgentToolFile:$};export{it as default,x as parts};
