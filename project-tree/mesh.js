// Fusion export format. The two counts are followed by XYZ float32 vertices
// and zero-based triangle indices, all little-endian.
export function parseMesh(bytes) {
  if (bytes.byteLength < 8) throw new Error("The CAD export is incomplete.");
  const header = new DataView(bytes);
  const vertexCount = header.getUint32(0, true);
  const faceCount = header.getUint32(4, true);
  if (!vertexCount || !faceCount || bytes.byteLength !== 8 + 12*(vertexCount+faceCount)) throw new Error("The CAD export has an invalid mesh header.");
  const points = new Float32Array(bytes,8,vertexCount*3);
  const indices = new Uint32Array(bytes,8+vertexCount*12,faceCount*3);
  if (indices.some(index => index >= vertexCount) || points.some(value => !Number.isFinite(value))) throw new Error("The CAD export has invalid vertices or triangles.");
  return {points,indices};
}

export function createMeshView(canvas) {
  const ctx = canvas.getContext("2d");
  const directions = {left:[-.32,0],right:[.32,0],up:[0,.24],down:[0,-.24]};
  let mesh, frame = 0, yaw, tilt, drag, center, radius;
  const draw = () => {
    const width = canvas.clientWidth || 680;
    const height = canvas.clientHeight || 370;
    const ratio = Math.min(2,window.devicePixelRatio || 1);
    canvas.width = width*ratio; canvas.height = height*ratio;
    ctx.scale(ratio,ratio);
    ctx.fillStyle = "#101826"; ctx.fillRect(0,0,width,height);
    ctx.strokeStyle = "#223147"; ctx.lineWidth = 1;
    ctx.beginPath();
    for (let x=0;x<width;x+=24) { ctx.moveTo(x,0); ctx.lineTo(x,height); }
    for (let y=0;y<height;y+=24) { ctx.moveTo(0,y); ctx.lineTo(width,y); }
    ctx.stroke();
    if (!mesh) return;
    const {points,indices} = mesh;
    const scale = Math.min(width,height)*.43/radius;
    const sx = new Float32Array(points.length/3);
    const sy = new Float32Array(sx.length);
    const depth = new Float32Array(sx.length);
    const cy = Math.cos(yaw), sn = Math.sin(yaw), ct = Math.cos(tilt), st = Math.sin(tilt);
    for (let i=0;i<sx.length;i++) {
      const x = points[3*i]-center[0], y = points[3*i+1]-center[1], z = points[3*i+2]-center[2];
      const u = x*cy-y*sn, v = x*sn+y*cy;
      sx[i] = width/2+u*scale;
      sy[i] = height/2-(z*ct-v*st)*scale;
      depth[i] = v*ct+z*st;
    }
    const faces = [];
    const step = drag ? 3*Math.max(1,Math.ceil(indices.length/45000)) : 3;
    for (let i=0;i<indices.length;i+=step) {
      const a = indices[i], b = indices[i+1], c = indices[i+2];
      const ux = sx[b]-sx[a], uy = sy[b]-sy[a], uz = (depth[b]-depth[a])*scale;
      const vx = sx[c]-sx[a], vy = sy[c]-sy[a], vz = (depth[c]-depth[a])*scale;
      const nx = uy*vz-uz*vy, ny = uz*vx-ux*vz, nz = ux*vy-uy*vx;
      if (Math.abs(nz)<.04) continue;
      const light = Math.abs((nx*-.28+ny*.38+nz*.88)/Math.hypot(nx,ny,nz));
      faces.push([a,b,c,depth[a]+depth[b]+depth[c],22+32*light]);
    }
    faces.sort((a,b) => a[3]-b[3]);
    for (const [a,b,c,,light] of faces) {
      ctx.fillStyle = `hsl(176 38% ${light}%)`;
      ctx.beginPath(); ctx.moveTo(sx[a],sy[a]); ctx.lineTo(sx[b],sy[b]); ctx.lineTo(sx[c],sy[c]); ctx.closePath(); ctx.fill();
    }
  };
  const schedule = () => { cancelAnimationFrame(frame); frame = requestAnimationFrame(draw); };
  const reset = () => { yaw = -.48; tilt = .55; schedule(); };
  function rotate(direction) {
    if (!directions[direction]) return;
    const [dx,dy] = directions[direction];
    yaw += dx;
    tilt = Math.max(-1.45,Math.min(1.45,tilt+dy));
    schedule();
  }
  canvas.addEventListener("pointerdown", event => {
    drag = [event.clientX,event.clientY];
    canvas.setPointerCapture(event.pointerId);
  });
  canvas.addEventListener("pointermove", event => {
    if (!drag) return;
    yaw += (event.clientX-drag[0])*.014;
    tilt = Math.max(-1.45,Math.min(1.45,tilt+(event.clientY-drag[1])*.012));
    drag = [event.clientX,event.clientY];
    schedule();
  });
  for (const type of ["pointerup","pointercancel"]) canvas.addEventListener(type,() => { drag = null; schedule(); });
  canvas.addEventListener("keydown",event => {
    if (!event.key.startsWith("Arrow")) return;
    event.preventDefault();
    rotate(event.key.toLowerCase().slice(5));
  });
  new ResizeObserver(schedule).observe(canvas);
  return {
    reset,rotate,
    load(data) {
      mesh = data;
      const lo = [Infinity,Infinity,Infinity], hi = [-Infinity,-Infinity,-Infinity];
      for (let i=0;i<data.points.length;i++) {
        const axis = i%3;
        lo[axis] = Math.min(lo[axis],data.points[i]); hi[axis] = Math.max(hi[axis],data.points[i]);
      }
      center = lo.map((value,axis) => (value+hi[axis])/2);
      radius = Math.hypot(...hi.map((value,axis) => value-center[axis])) || 1;
      reset();
    },
    clear() { mesh = null; schedule(); },
  };
}
