import { initial, metrics, statuses, projectLinks } from "./branches.js";
import { createMeshView, parseMesh } from "./mesh.js";

const icons = {
  branch:'<path d="M6 3v12M18 6a6 6 0 0 1-6 6H6"/><circle cx="6" cy="18" r="3"/><circle cx="18" cy="3" r="3"/>',
  git:'<path d="m12 2 10 10-10 10L2 12zM8 7l8 8M11 10v6"/><circle cx="11" cy="10" r="1"/><circle cx="16" cy="15" r="1"/>',
  layers:'<path d="m12 3 9 5-9 5-9-5zM3 12l9 5 9-5M3 16l9 5 9-5"/>',
  refresh:'<path d="M20 10a8 8 0 0 0-14-4L3 9m0-5v5h5m-4 5a8 8 0 0 0 14 4l3-3m0 5v-5h-5"/>',
  search:'<circle cx="10.5" cy="10.5" r="6.5"/><path d="m16 16 4 4"/>',
  file:'<path d="M6 3h8l4 4v14H6zM14 3v5h4M9 12h6m-6 4h6"/>',
  cube:'<path d="m12 3 9 5v8l-9 5-9-5V8zM3 8l9 5 9-5m-9 5v8"/>',
  download:'<path d="M12 3v12m-5-5 5 5 5-5M4 16v5h16v-5"/>',
  edit:'<path d="m5 16-1 4 4-1L19 8l-3-3zM14 7l3 3"/>',
  close:'<path d="m6 6 12 12M18 6 6 18"/>',
  alert:'<path d="m12 3 10 17H2zM12 9v5m0 3h.01"/>',
  check:'<path d="m5 12 4 4L19 6"/>',
  clock:'<circle cx="12" cy="12" r="9"/><path d="M12 6v6l4 3"/>',
  commit:'<circle cx="12" cy="12" r="4"/><path d="M2 12h6m8 0h6"/>',
};
const icon = (name) => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${icons[name]}</svg>`;
document.querySelectorAll("[data-icon]").forEach(el => el.innerHTML = icon(el.dataset.icon));
const $ = (selector) => document.querySelector(selector);
const esc = value => String(value ?? "").replace(/[&<>"']/g, char => ({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[char]));
let overrides = {};
const records = () => initial.map(item => overrides[item.id] || item)
  .concat(Object.values(overrides).filter(item => !initial.some(base => base.id === item.id)));
const find = id => records().find(item => item.id === id);
let selected = "option-b";
let view = "tree";
let compare = new Set(["raised-mount","option-b","option-c"]);
let git = null;
let showVersions = false;
let selectedVersion = null;
let cadModels = [];
let fusionJobRunning = false;
// Verified copy points. Integration to A has project lineage only.
let copyPoints = {};
let connectionError = "";
let lastOutput = "";
let busy = false;
let editorId = "";
let toastTimer;
let gitTarget = "";
let gitRemote = "";
let commitDraft = "";
const marked = new Set();
const meshViewer = createMeshView($("#mesh-view"));
let meshRequest;

function status(item) {
  const info = statuses[item.status] || statuses.proposed;
  return `<span class="status ${info.tone}"><i></i>${info.label}</span>`;
}
function safeHref(path) {
  if (path.startsWith("https://")) {
    try { return new URL(path).href; } catch { return ""; }
  }
  if (path.includes("\\") || !path.split("/").every(part => part && !part.startsWith(".")) || path.includes(":")) return "";
  return path.split("/").map(encodeURIComponent).join("/");
}
function link(item) {
  const href = safeHref(item.path);
  return href ? `<a href="${esc(href)}" target="_blank" rel="noopener noreferrer">${icon("file")}<span>${esc(item.title)}</span></a>` : "";
}
function branchDot(item) { return `<i class="branch-dot ${esc(item.color)}"></i>`; }
function meshPath(item) {
  return item.links.find(link => link.path.startsWith("studies/") && link.path.endsWith("/geometry.json"))?.path.replace(/geometry\.json$/,"moving_mesh.bin");
}
async function fusionJob(args) {
  if (fusionJobRunning) return;
  fusionJobRunning = true;
  $("#refresh-fusion").disabled = true;
  try {
    const job = await action(args);
    notify(args.action === "refresh-fusion" ? "Reading Fusion version history…" : "Opening the linked cloud model in Fusion…");
    for (let attempt = 0; attempt < 90; attempt++) {
      await new Promise(resolve => setTimeout(resolve,1000));
      const response = await fetch(`api/fusion-open?job=${encodeURIComponent(job)}`);
      const result = await response.json();
      if (!response.ok) throw new Error(result.error);
      if (result.status === "pending") continue;
      if (args.action === "refresh-fusion") await refresh();
      notify(result.message);
      return;
    }
    notify("Fusion has not responded. Check whether the add-in is running.");
  } catch (error) {
    notify(error.message);
  } finally {
    fusionJobRunning = false;
    $("#refresh-fusion").disabled = false;
  }
}
async function openMesh() {
  const item = find(selected);
  const path = meshPath(item);
  if (!path) return;
  meshRequest?.abort();
  const request = new AbortController();
  meshRequest = request;
  $("#cad-title").textContent = item.name;
  $("#cad-caption").textContent = item.cad + " · moving assembly mesh";
  $("#mesh-status").textContent = "Loading the Fusion export…";
  meshViewer.clear();
  $("#cad-preview").showModal();
  try {
    const response = await fetch(safeHref(path),{signal:request.signal});
    if (!response.ok) throw new Error("The moving mesh is missing in this checkout.");
    meshViewer.load(parseMesh(await response.arrayBuffer()));
    $("#mesh-status").textContent = "Drag or use the arrow keys to rotate.";
  } catch (err) {
    if (!request.signal.aborted) $("#mesh-status").textContent = err.message;
  }
}
$("#cad-preview").addEventListener("close",() => { meshRequest?.abort(); meshViewer.clear(); });
function valueText(value, field) {
  return typeof value === "number" ? value.toFixed(field.places) : (value || "—");
}
function valueTone(value, field) {
  if (typeof value !== "number" || field.key.startsWith("pitch")) return "";
  return (field.key === "gap" ? value >= field.limit : value <= field.limit) ? "value-good" : "value-bad";
}
function pairHTML(pair = [], field) {
  return [0,1].map(index => `<span class="${valueTone(pair[index],field)}">${esc(valueText(pair[index],field))}</span>`).join('<span class="divider">/</span>');
}
function stamp(date) {
  if (!date) return "";
  const parsed = new Date(date + "T00:00:00Z");
  if (Number.isNaN(parsed.getTime())) return date;
  return new Intl.DateTimeFormat("en-GB",{day:"numeric",month:"short",timeZone:"UTC"}).format(parsed);
}
function notify(message) {
  const toast = $("#toast");
  toast.textContent = message;
  toast.hidden = false;
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => { toast.hidden = true; }, 4500);
}
function setView(name) {
  view = name;
  document.querySelectorAll(".page").forEach(el => el.hidden = el.id !== `${name}-view`);
  document.querySelectorAll(".navigation [data-view]").forEach(el => {
    if (el.dataset.view === name) el.setAttribute("aria-current","page");
    else el.removeAttribute("aria-current");
  });
  render();
}
function selectBranch(id, focus = false) {
  if (selected !== id) selectedVersion = null;
  selected = id;
  setView("tree");
  if (!$("#branch-graph").querySelector(`[data-branch="${CSS.escape(id)}"]`) && $("#branch-search").value) {
    $("#branch-search").value = "";
    renderGraph();
  }
  revealBranch(id,focus);
}
function renderSidebar() {
  $("#branch-nav").innerHTML = records().map(item => `<button data-branch="${esc(item.id)}" ${selected === item.id && view === "tree" ? 'aria-current="true"' : ""}>${branchDot(item)}<span>${esc(item.type)}</span></button>`).join("");
  $("#project-links").innerHTML = projectLinks.map(link).join("");
  const count = $("#change-count");
  count.hidden = !git?.changes.length;
  count.textContent = git?.changes.length || "";
}
function fusionVersions(branch) {
  const link = git?.fusionLinks?.[branch];
  if (!link) return [];
  const history = git?.fusionHistory?.[branch];
  if (history?.id === link.id && history.versions.length) return history.versions;
  // The link setup recorded the latest number, but has no dates or save notes.
  return Array.from({length:link.version},(_, i) => ({number:i+1}));
}
function modelExports(branch, version) {
  return cadModels.filter(model => model.branch === branch && model.version === version);
}
function versionDate(epoch) {
  return epoch ? new Date(epoch*1000).toLocaleString(undefined,{dateStyle:"medium",timeStyle:"short"}) : "";
}
function renderVersionGraph(shown, matching) {
  const viewport = $("#branch-graph");
  const {scrollLeft,scrollTop} = viewport;
  const nodeW = 100, nodeH = 48, labelW = 160, dx = 120, dy = 64, pad = 14;
  const geometry = new Map(), wires = [], elements = [], boxes = [];
  const rows = new Map();
  let columns = 1;
  const visible = new Set(shown.map(item => item.id));
  function offset(item) {
    const point = copyPoints[item.id];
    return point && point[0] === item.parent && visible.has(point[0]) ? offset(find(point[0])) + point[1] : 0;
  }
  shown.forEach((item, lane) => {
    const y = pad + lane*dy;
    rows.set(item.id,y + nodeH/2);
    boxes.push({left:pad,top:y,width:labelW,height:nodeH});
    elements.push(`<button class="branch-card history-label ${esc(item.color)}${item.id === selected ? " selected" : ""}${matching.has(item.id) ? "" : " ancestor"}" data-branch="${esc(item.id)}" aria-pressed="${item.id === selected}">${branchDot(item)}${esc(item.type)}</button>`);
    const versions = fusionVersions(item.id);
    let previous;
    for (const version of versions) {
      const column = offset(item) + version.number - 1;
      columns = Math.max(columns,column+1);
      const x = pad + labelW + 38 + column*dx;
      const position = {x,y:y+nodeH/2};
      geometry.set(`${item.id}:${version.number}`,position);
      if (previous) wires.push(`<path class="wire ${esc(item.color)}" d="M${previous.x+nodeW} ${position.y} H${x}"/>`);
      previous = position;
      const linked = modelExports(item.id,version.number);
      const note = linked.some(model => !model.draft) ? "Test export" : linked.length ? "Draft export" :
        version === versions.at(-1) ? "Latest saved" : "";
      const active = item.id === selected && selectedVersion === version.number;
      boxes.push({left:x,top:y,width:nodeW,height:nodeH});
      elements.push(`<button class="branch-card version-node ${esc(item.color)}${active ? " selected" : ""}" data-version-branch="${esc(item.id)}" data-version="${version.number}" aria-label="${esc(item.type)} v${version.number}${note ? `, ${note}` : ""}" aria-pressed="${active}"><strong>v${version.number}</strong><small>${note}</small></button>`);
    }
    if (!versions.length) {
      boxes.push({left:pad+labelW+38,top:y+15});
      elements.push('<span class="no-version">No linked Fusion history</span>');
    }
  });
  for (const item of shown) {
    if (!rows.has(item.parent)) continue;
    const copy = copyPoints[item.id];
    const from = copy?.[0] === item.parent && geometry.get(`${item.parent}:${copy[1]}`);
    const to = from && geometry.get(`${item.id}:1`);
    if (from && to) {
      const start = from.x+nodeW, end = to.x, mid = (start+end)/2;
      wires.push(`<path class="wire ${esc(item.color)}" d="M${start} ${from.y} C${mid} ${from.y} ${mid} ${to.y} ${end} ${to.y}"/>`);
    } else {
      const edge = pad+labelW, a=rows.get(item.parent), b=rows.get(item.id), bend=edge+20;
      wires.push(`<path class="wire project-wire ${esc(item.color)}" d="M${edge} ${a} H${bend} V${b} H${edge}"/>`);
    }
  }
  const width = 2*pad+labelW+38+nodeW+(columns-1)*dx;
  const height = 2*pad+nodeH+(shown.length-1)*dy;
  viewport.innerHTML = `<div class="tree-canvas"><svg class="lineage" width="${width}" height="${height}" aria-hidden="true">${wires.join("")}</svg>${elements.join("")}</div>`;
  const canvas = viewport.firstElementChild;
  Object.assign(canvas.style,{width:`${width}px`,height:`${height}px`});
  [...canvas.children].slice(1).forEach((element,index) => {
    for (const [key,value] of Object.entries(boxes[index])) element.style[key] = `${value}px`;
  });
  viewport.scrollTo(scrollLeft,scrollTop);
  updateGraphControls();
}
function renderGraph() {
  const items = records();
  const viewport = $("#branch-graph");
  $("#lineage-heading").textContent = showVersions ? "CAD version history" : "Branch lineage";
  $("#graph-mode").setAttribute("aria-pressed",showVersions);
  $("#refresh-fusion").hidden = !showVersions;
  $("#graph-note").textContent = showVersions ? "Saved versions run left to right · dashed lines show project lineage" : "Parents on the left, forks on the right";
  const byId = new Map(items.map(item => [item.id,item]));
  const query = $("#branch-search").value.trim().toLowerCase();
  const matching = new Set(items.filter(item => `${item.name} ${item.type} ${item.cad} ${item.ref} ${statuses[item.status]?.label}`.toLowerCase().includes(query)).map(item => item.id));
  const visible = new Set(matching);
  for (const id of matching) {
    let parent = byId.get(id)?.parent;
    while (parent && !visible.has(parent)) { visible.add(parent); parent = byId.get(parent)?.parent; }
  }
  const shown = items.filter(item => visible.has(item.id));
  $("#branch-count").textContent = query ? `${matching.size} matching branches` : `${items.length} design records`;
  if (!shown.length) {
    viewport.innerHTML = '<p class="empty">No design branches match that search.</p>';
    updateGraphControls();
    return;
  }
  if (showVersions) { renderVersionGraph(shown,matching); return; }
  const cardWidth = 206, cardHeight = 100, columnStep = 248, laneStep = 122, margin = 18;
  const children = new Map();
  for (const item of shown) {
    if (!children.has(item.parent)) children.set(item.parent,[]);
    children.get(item.parent).push(item);
  }
  const pos = new Map();
  let lane = 0, columns = 0;
  function place(item, column) {
    pos.set(item.id, {x:margin + column*columnStep,y:margin + lane*laneStep});
    columns = Math.max(columns,column + 1);
    const forks = children.get(item.id) || [];
    if (forks.length) forks.forEach(fork => place(fork,column + 1));
    else lane++;
  }
  shown.filter(item => !visible.has(item.parent)).forEach(item => place(item,0));
  const width = 2*margin + cardWidth + (columns-1)*columnStep;
  const height = 2*margin + cardHeight + (lane-1)*laneStep;
  const connections = shown.filter(item => pos.has(item.parent)).map(item => {
    const a = pos.get(item.parent), b = pos.get(item.id);
    const start = a.x + cardWidth, end = b.x;
    const mid = (start + end)/2, from = a.y + cardHeight/2, to = b.y + cardHeight/2;
    return `<path class="wire ${esc(item.color)}" d="M${start} ${from} C${mid} ${from} ${mid} ${to} ${end} ${to}"/>`;
  }).join("");
  const {scrollLeft,scrollTop} = viewport;
  viewport.innerHTML = `<div class="tree-canvas">
    <svg class="lineage" viewBox="0 0 ${width} ${height}" width="${width}" height="${height}" aria-hidden="true">${connections}</svg>
    ${[...pos.keys()].map(id => {
      const item = byId.get(id);
      return `<button class="branch-card ${esc(item.color)}${id===selected?" selected":""}${matching.has(id)?"":" ancestor"}" data-branch="${esc(id)}" aria-pressed="${id===selected}">
        <span class="card-type">${branchDot(item)}${esc(item.type)}</span><span class="card-name">${esc(item.name)}</span>
        <span class="card-status">${status(item)}<small>${esc(stamp(item.date))}</small></span></button>`;
    }).join("")}</div>`;
  const canvas = viewport.firstElementChild;
  canvas.style.width = `${width}px`;
  canvas.style.height = `${height}px`;
  canvas.querySelectorAll(".branch-card").forEach(card => {
    const {x,y} = pos.get(card.dataset.branch);
    Object.assign(card.style,{left:`${x}px`,top:`${y}px`,width:`${cardWidth}px`,height:`${cardHeight}px`});
  });
  viewport.scrollTo(scrollLeft,scrollTop);
  updateGraphControls();
}
function updateGraphControls() {
  const {scrollLeft,scrollWidth,clientWidth} = $("#branch-graph");
  $("#graph-back").disabled = scrollLeft <= 1;
  $("#graph-next").disabled = scrollLeft + clientWidth >= scrollWidth - 1;
}
function revealBranch(id, focus = false) {
  const viewport = $("#branch-graph");
  const card = viewport.querySelector(`[data-branch="${CSS.escape(id)}"]`);
  if (!card) return;
  const left = card.offsetLeft - 10, top = card.offsetTop - 10;
  const right = left + card.offsetWidth + 20, bottom = top + card.offsetHeight + 20;
  viewport.scrollTo(
    Math.min(left, Math.max(viewport.scrollLeft,right-viewport.clientWidth)),
    Math.min(top, Math.max(viewport.scrollTop,bottom-viewport.clientHeight))
  );
  if (focus) card.focus({preventScroll:true});
}
function versionDetails(item, fusion) {
  if (!showVersions || !fusion) return "";
  const versions = fusionVersions(item.id);
  const picked = versions.find(version => version.number === selectedVersion);
  if (!picked) return '<div class="version-detail">Select a version to inspect its Fusion metadata and test exports.</div>';
  const history = git.fusionHistory?.[item.id];
  const fetched = history?.id === fusion.id ? history.updated : null;
  const models = modelExports(item.id,picked.number);
  const copy = picked.number === 1 && copyPoints[item.id]?.[0] === item.parent ? copyPoints[item.id] : null;
  return `<div class="version-detail">
    <div class="section-heading"><h3>Saved Fusion v${picked.number}</h3><button class="plain-button" data-do="open-version" data-number="${picked.number}">Open v${picked.number} in Fusion</button></div>
    <p>${esc(versionDate(picked.created))} ${esc(picked.description || (!fetched ? "Refresh from Fusion for save dates and notes." : ""))}</p>
    ${copy ? `<p>Copied from ${esc(find(copy[0]).type)} v${copy[1]}.</p>` : ""}
    ${models.length ? `<p>Isolator Designer CAD models</p><ul>${models.map(model => `<li>${esc(model.label)}${model.draft ? " · export includes unsaved changes based on this version" : ""}</li>`).join("")}</ul>` : "<p>No catalogued test export for this saved version.</p>"}
  </div>`;
}
function renderInspector() {
  const item = find(selected);
  if (!item) return;
  const parent = find(item.parent);
  const fusion = git?.fusionLinks?.[item.id];
  $("#inspector").innerHTML = `
    <div class="inspector-heading"><div class="inspector-top"><span class="eyebrow">${branchDot(item)}${esc(item.type)}</span><button class="button icon-button" data-do="edit" aria-label="Edit ${esc(item.name)}">${icon("edit")}</button></div>
    <h2>${esc(item.name)}</h2><div class="branch-context">${status(item)}${parent ? `<button data-branch="${esc(parent.id)}" class="plain-button">${icon("branch")}${esc(parent.name)}</button>` : ""}</div></div>
    <div class="inspector-body"><p class="summary">${esc(item.summary || "Add a design summary to this fork.")}</p>
    <div class="cad-line">${icon("cube")}<div><strong>CAD baseline</strong><span>${esc(item.cad || "Pending")}</span></div>${meshPath(item) ? '<button class="plain-button" data-do="preview-cad">Preview CAD</button>' : ""}</div>
    ${fusion ? `<div class="fusion-line"><div><strong>${esc(fusion.name)}</strong><small>Cloud v${esc(fusionVersions(item.id).at(-1)?.number || fusion.version)}${git?.fusionHistory?.[item.id]?.id === fusion.id ? "" : " at link setup"}</small></div><div class="fusion-actions"><a class="plain-button" href="${esc(fusion.url)}" target="_blank" rel="noopener noreferrer">Fusion web</a><button class="button" data-do="open-fusion">${icon("cube")}Open in Fusion</button></div></div>` : ""}
    ${versionDetails(item,fusion)}
    <div class="section-heading"><h3>Vibration &amp; clearance</h3><small>EARTH / MARS</small></div>
    <div class="metric-grid">${metrics.map(field => `<div class="metric"><div>${esc(field.short)} ${field.unit ? `<span>${field.unit}</span>` : ""}</div><strong>${pairHTML(item.values[field.key],field)}</strong></div>`).join("")}</div>
    <div class="next-check">${icon("alert")}<div><h3>Next check</h3><p>${esc(item.next || "Add the next check or decision.")}</p></div></div>
    ${item.parameters.length ? `<details class="inspector-details"><summary>Design parameters <span>${item.parameters.length}</span></summary><dl>${item.parameters.map(([key,val]) => `<div><dt>${esc(key)}</dt><dd>${esc(val)}</dd></div>`).join("")}</dl></details>` : ""}
    <details class="inspector-details" open><summary>Evidence files <span>${item.links.length}</span></summary><div class="evidence">${item.links.map(link).join("") || '<p>No references attached.</p>'}</div></details>
    <div class="git-mapping">${icon("git")}<span>${item.ref ? `Git branch <code>${esc(item.ref)}</code>` : "No Git branch linked"}</span><button class="plain-button" data-do="inspect-git">Git workspace</button></div></div>`;
}
function renderCompare() {
  const chosen = records().filter(item => compare.has(item.id));
  $("#compare-view").innerHTML = `
    <div class="page-heading"><div><div class="breadcrumb"><span>Rover isolation</span> / Workspace</div><h1>Compare layouts</h1><p>Review the model results and fit constraints side by side.</p></div></div>
    <section class="panel compare-panel"><div class="panel-heading"><div><h2>Design comparison</h2><small>Pairs are Earth / Mars</small></div></div>
    <div class="compare-choices">${records().map(item => `<label class="check"><input type="checkbox" data-compare="${esc(item.id)}" ${compare.has(item.id)?"checked":""}>${branchDot(item)}${esc(item.type)}</label>`).join("")}</div>
    ${chosen.length ? `<div class="table-scroll"><table><thead><tr><th scope="col">Measure</th>${chosen.map(item => `<th scope="col"><button class="plain-button" data-branch="${esc(item.id)}">${branchDot(item)}${esc(item.name)}</button><small>${esc(item.type)}</small></th>`).join("")}</tr></thead>
    <tbody>${metrics.map(field => `<tr><th scope="row">${esc(field.label)}${field.unit ? ` (${field.unit})`:""}</th>${chosen.map(item => `<td class="tabular">${pairHTML(item.values[field.key],field)}</td>`).join("")}</tr>`).join("")}
    <tr><th scope="row">CAD baseline</th>${chosen.map(item => `<td>${esc(item.cad || "Pending")}</td>`).join("")}</tr>
    <tr><th scope="row">Status</th>${chosen.map(item => `<td>${status(item)}</td>`).join("")}</tr>
    <tr><th scope="row">Next check</th>${chosen.map(item => `<td>${esc(item.next || "Pending")}</td>`).join("")}</tr></tbody></table></div>` : '<p class="empty">Select at least one design record.</p>'}
    <p class="comparison-note">Results use each layout’s own selected stiffness. Pitch above 1 means amplification. Nominal clearance excludes the example tolerance allowance.</p></section>`;
}
function renderGit() {
  const heading = `<div class="page-heading"><div><div class="breadcrumb"><span>Rover isolation</span> / Workspace</div><h1>Git workspace</h1><p>Manage the real repository branches, staging area and remotes.</p></div></div>`;
  if (!git) {
    $("#git-view").innerHTML = heading + `<div class="panel empty">${esc(connectionError || "Checking the Git checkout…")}</div>`;
    return;
  }
  const target = gitTarget && git.branches.some(branch => branch.name === gitTarget && branch.name !== git.branch) ? gitTarget : git.branches.find(branch => branch.name !== git.branch)?.name || "";
  const remote = git.remotes.includes(gitRemote) ? gitRemote : git.remotes[0] || "";
  gitTarget = target;
  gitRemote = remote;
  const disabled = condition => condition || busy ? "disabled" : "";
  $("#git-view").innerHTML = heading + `
    <div class="git-overview panel"><div><span>${icon("git")}<strong>${esc(git.branch || "Detached HEAD")}</strong></span><small>${git.upstream ? `${esc(git.upstream)} · ${git.ahead} ahead · ${git.behind} behind` : "No upstream configured"}</small></div><div class="git-network">
    <label class="sr-only" for="remote">Git remote</label><select id="remote" ${disabled(!remote)}>${git.remotes.map(name => `<option ${name===remote?"selected":""}>${esc(name)}</option>`).join("")}</select>
    <button class="button" data-git="fetch" ${disabled(!remote)}>Fetch</button><button class="button" data-git="pull" ${disabled(!git.upstream || !!git.changes.length || git.merging)}>Pull fast-forward</button><button class="button primary" data-git="push" ${disabled(!remote || !git.branch || git.merging)}>Push</button></div></div>
    ${git.merging ? `<div class="merge-notice">${icon("alert")}<span>A merge is in progress. Resolve conflicts in your editor, stage the resolutions, then commit.</span><button class="button" data-git="abort" ${disabled(false)}>Abort merge</button></div>` : ""}
    <div class="git-grid">
    <section class="panel"><div class="panel-heading"><div><h2>Changed files</h2><small>${git.changes.length} in this worktree</small></div></div>
      ${git.changes.length ? `<div class="change-list">${git.changes.map(file => `<div class="change"><label><input type="checkbox" data-file="${esc(file.path)}" ${marked.has(file.path)?"checked":""}><code>${esc(file.code)}</code><span>${esc(file.old ? file.old+" → "+file.path : file.path)}</span></label><button class="plain-button" data-git="diff" data-target="${esc(file.path)}" aria-label="Diff for ${esc(file.path)}" ${disabled(false)}>Diff</button></div>`).join("")}</div><div class="git-controls"><button class="button" data-do="select-files">Select all</button><button class="button" data-git="stage" ${disabled(false)}>Stage selected</button><button class="button" data-git="unstage" ${disabled(false)}>Unstage selected</button></div>` : '<p class="empty compact">The worktree is clean.</p>'}
      <form id="commit-form"><label>Commit message<input name="message" value="${esc(commitDraft)}" required maxlength="2000" placeholder="Summarize the staged changes"></label><button class="button primary" type="submit" ${disabled(!git.branch || !git.merging && !git.changes.some(file => ![" ","?","!"].includes(file.code[0])))}>${icon("commit")}Commit staged</button></form>
    </section>
    <section class="panel"><div class="panel-heading"><div><h2>Local branches</h2><small>Checked-out destination · ${esc(git.branch || "none")}</small></div><button class="button" data-do="new">${icon("branch")}New fork</button></div>
      <div class="branch-list">${git.branches.map(branch => `<div><i class="branch-dot ${branch.name===git.branch?"mint":"blue"}"></i><div><code>${esc(branch.name)}</code><small>${esc(branch.rev)} · ${esc(branch.subject)}</small></div>${branch.name===git.branch ? '<span class="status mint"><i></i>Current</span>' : branch.otherWorktree ? '<span class="status gray">Other worktree</span>' : `<button class="button" data-git="switch" data-target="${esc(branch.name)}" ${disabled(!!git.changes.length || git.merging)}>Switch</button>`}</div>`).join("")}</div>
      <div class="merge-controls"><label>Merge branch into ${esc(git.branch || "current")}<select id="merge-target" ${disabled(!target)}>${git.branches.filter(branch => branch.name!==git.branch).map(branch => `<option ${target===branch.name?"selected":""}>${esc(branch.name)}</option>`).join("")}</select></label><button class="button" data-git="merge" ${disabled(!target || !git.branch || !!git.changes.length || git.merging)}>Merge</button></div>
      <div class="git-controls"><button class="button" data-git="forge-fork" ${disabled(!remote || !git.forge)}>Fork on GitHub</button></div>
    </section></div>
    <section class="panel history-panel"><div class="panel-heading"><div><h2>Recent commits</h2><small>Current worktree history</small></div></div>
      <ul class="history">${git.history.map(commit => `<li>${icon("commit")}<code>${esc(commit.rev)}</code><span>${esc(commit.subject)}</span><time datetime="${esc(commit.date)}">${esc(stamp(commit.date))}</time></li>`).join("")}</ul></section>
    ${lastOutput ? `<section class="panel action-output"><h2>Git output</h2><pre>${esc(lastOutput)}</pre></section>` : ""}`;
}
function render() {
  renderSidebar();
  if (view === "tree") { renderGraph(); renderInspector(); }
  else if (view === "compare") renderCompare();
  else renderGit();
  $("#worktree").textContent = git ? `${git.branch || "Detached HEAD"}${git.ahead ? ` · ${git.ahead} ahead` : ""}` : connectionError ? "Git offline" : "Checking Git…";
}
async function refresh() {
  try {
    const [response, catalog, graph] = await Promise.all([
      fetch("api/state", {cache:"no-store"}),
      fetch("cad-models.json").then(result => result.ok ? result.json() : []).catch(() => []),
      fetch("fusion-graph.json").then(result => result.ok ? result.json() : []).catch(() => []),
    ]);
    cadModels = catalog;
    copyPoints = Object.fromEntries(graph.filter(row => row.parentVersion).map(row => [row.branch,[row.parent,row.parentVersion]]));
    const data = await response.json();
    if (!response.ok) throw new Error(data.error || "Git status unavailable.");
    git = data;
    overrides = git.designs;
    if (!find(selected)) selected = "option-b";
    connectionError = "";
    const names = new Set(git.changes.map(file => file.path));
    [...marked].filter(path => !names.has(path)).forEach(path => marked.delete(path));
  } catch {
    git = null;
    connectionError = "Start the local project server to connect this view to Git.";
  }
  render();
}
async function action(args) {
  if (!git || busy) throw new Error("Git is unavailable or already running an action.");
  const token = git.token;
  const payload = {current:git.branch,...args};
  busy = true;
  render();
  try {
    const response = await fetch("api/action", {method:"POST", headers:{"Content-Type":"application/json","X-Rover-Token":token}, body:JSON.stringify(payload)});
    const data = await response.json();
    if (!response.ok) throw new Error(data.error || "Git action failed.");
    const output = data.output || "Git action complete.";
    if (!["diff","open-fusion","refresh-fusion"].includes(args.action)) {
      lastOutput = output;
      notify(output.split("\n")[0]);
    }
    return output;
  } catch (error) {
    lastOutput = error.message;
    notify(error.message.split("\n")[0]);
    throw error;
  } finally {
    busy = false;
    await refresh();
  }
}
function confirmAction(title, message, label) {
  const dialog = $("#confirm");
  $("#confirm-title").textContent = title;
  $("#confirm-body").textContent = message;
  $("#confirm-action").textContent = label;
  dialog.returnValue = "cancel";
  dialog.showModal();
  return new Promise(resolve => dialog.addEventListener("close", () => resolve(dialog.returnValue === "confirm"), {once:true}));
}
function openEditor(editing = false) {
  const item = find(selected);
  editorId = editing ? selected : "";
  $("#editor-title").textContent = editing ? "Edit design branch" : "New fork";
  $("#editor-help").textContent = editing ? "Update the design record and its optional Git link." : "Record a design fork and optionally create a local Git branch.";
  const saveButton = $("#save-editor");
  saveButton.textContent = editing ? "Save changes" : "Create fork";
  saveButton.disabled = !git || !!git.designError;
  $("#editor-error").textContent = git?.designError || (git ? "" : "Connect to the project server to save this record.");
  const form = $("#editor-form");
  form.reset();
  const f = form.elements;
  const ancestors = id => {
    const result = new Set();
    for (let parent = find(id)?.parent; parent && !result.has(parent); parent = find(parent)?.parent) result.add(parent);
    return result;
  };
  const parents = records().filter(parent => !editing || parent.id !== item.id && !ancestors(parent.id).has(item.id));
  f.parent.innerHTML = '<option value="">No parent</option>' + parents.map(parent => `<option value="${esc(parent.id)}">${esc(parent.name)}</option>`).join("");
  f.status.innerHTML = Object.entries(statuses).map(([id,info]) => `<option value="${id}">${info.label}</option>`).join("");
  f.base.innerHTML = (git?.branches || []).map(branch => `<option>${esc(branch.name)}</option>`).join("");
  f.parent.value = editing ? item.parent : selected;
  f.status.value = editing ? item.status : "proposed";
  f.createGit.disabled = editing || !git?.branches.length;
  f.base.disabled = f.createGit.disabled;
  f.base.value = git?.branches.some(branch => branch.name === item.ref) ? item.ref : git?.branch || f.base.options[0]?.value || "";
  if (editing) {
    ["name","type","cad","summary","next","ref"].forEach(key => { f[key].value = item[key] || ""; });
    metrics.forEach(field => { f[field.key].value = item.values[field.key]?.join(" / ") || ""; });
    f.parameters.value = item.parameters.map(([a,b]) => a+" = "+b).join("\n");
    f.links.value = item.links.map(({title,path}) => title+" = "+path).join("\n");
  }
  $("#editor").showModal();
}
function readEntries(text, name) {
  return text.split("\n").map(line => line.trim()).filter(Boolean).map(line => {
    const split = line.indexOf("=");
    const pair = [line.slice(0,split).trim(),line.slice(split+1).trim()];
    if (split < 1 || pair.some(value => !value)) throw new Error(`Use label = value for each ${name}.`);
    return pair;
  });
}
$("#editor-form").addEventListener("submit", async event => {
  event.preventDefault();
  const f = new FormData(event.target);
  const get = key => String(f.get(key) || "").trim();
  const previous = editorId ? find(editorId) : null;
  const error = $("#editor-error");
  const button = $("#save-editor");
  button.disabled = true;
  error.textContent = "";
  try {
    if (!get("name")) throw new Error("Enter a branch name.");
    const values = {};
    for (const field of metrics) {
      if (!get(field.key)) continue;
      const parts = get(field.key).split("/").map(value => value.trim());
      if (parts.length !== 2 || parts.some(value => !value)) throw new Error(`Enter an Earth / Mars pair for ${field.label}.`);
      values[field.key] = parts.map(value => /^\d+(?:\.\d+)?$/.test(value) ? Number(value) : value);
    }
    const parameters = readEntries(get("parameters"),"parameter");
    const links = readEntries(get("links"),"reference").map(([title,path]) => {
      if (!safeHref(path)) throw new Error("References must be repository paths or HTTPS URLs.");
      return {title,path};
    });
    let ref = get("ref");
    if (f.has("createGit")) {
      if (!get("base")) throw new Error("Select a Git starting branch.");
      ref ||= get("name").toLowerCase().replace(/[^a-z0-9]+/g,"-").replace(/^-+|-+$/g,"");
      if (!ref) throw new Error("Enter a Git branch name.");
    } else if (ref && git && !git.branches.some(branch => branch.name === ref)) {
      throw new Error("Choose an existing Git branch name or enable branch creation.");
    }
    const item = {id:previous?.id || crypto.randomUUID(), name:get("name"), type:get("type") || "Design fork", parent:get("parent"), status:get("status"), ref,
      cad:get("cad"), summary:get("summary"), next:get("next"), date:previous?.date || new Intl.DateTimeFormat("en-CA",{timeZone:"Europe/London",year:"numeric",month:"2-digit",day:"2-digit"}).format(new Date()),
      color:previous?.color || ["blue","violet","teal","rose"][records().length % 4], values, parameters, links};
    await action({action:"save-design",record:item,createBranch:f.has("createGit"),base:get("base")});
    $("#editor").close();
    selectBranch(item.id);
  } catch (err) { error.textContent = err.message; } finally { button.disabled = false; }
});
async function onGit(button) {
  if (!git || busy) return;
  const cmd = button.dataset.git;
  const args = {action:cmd,current:git.branch};
  if (["fetch","push","forge-fork"].includes(cmd)) args.remote = gitRemote;
  if (cmd === "switch") args.target = button.dataset.target;
  if (cmd === "diff") args.path = button.dataset.target;
  if (cmd === "merge") args.target = gitTarget;
  if (["stage","unstage"].includes(cmd)) {
    if (!marked.size) { notify("Select changed files first."); return; }
    args.paths = [...marked];
  }
  const prompts = {
    merge:["Merge local branches",`Merge ${gitTarget} into the checked-out branch ${git.branch}? Conflicts may require resolution.`,"Merge"],
    push:["Push to remote",`Push ${git.branch} to ${gitRemote}? Git will upload its committed history to that remote.`,"Push branch"],
    abort:["Abort this merge", "Discard the current merge and its conflict resolutions.", "Abort merge"],
    "forge-fork":["Fork on GitHub",`Create a hosted fork of the GitHub repository configured as ${gitRemote} using your GitHub CLI account?`,"Create hosted fork"],
  };
  if (prompts[cmd] && !await confirmAction(...prompts[cmd])) return;
  try {
    const output = await action(args);
    if (cmd === "diff") {
      $("#diff-title").textContent = args.path;
      $("#diff-output").textContent = output;
      $("#diff").showModal();
    }
  } catch { /* The command output is displayed in Git workspace. */ }
}
document.addEventListener("click", event => {
  const button = event.target.closest("button");
  if (!button) return;
  const d = button.dataset;
  if (d.view) setView(d.view);
  if (d.branch) {
    selectBranch(d.branch,button.classList.contains("branch-card"));
    if (button.classList.contains("branch-card") && matchMedia("(max-width:890px)").matches) {
      $("#inspector").scrollIntoView({block:"start"});
    }
  }
  if (d.close) document.getElementById(d.close).close();
  if (d.git) onGit(button);
  if (d.do === "edit") openEditor(true);
  if (d.do === "preview-cad") openMesh();
  if (d.versionBranch) {
    selected = d.versionBranch;
    selectedVersion = Number(d.version);
    render();
    $("#branch-graph").querySelector(`[data-version-branch="${CSS.escape(selected)}"][data-version="${selectedVersion}"]`)?.focus({preventScroll:true});
  }
  if (d.do === "open-fusion") fusionJob({action:"open-fusion",branch:selected});
  if (d.do === "open-version") fusionJob({action:"open-fusion",branch:selected,version:Number(d.number)});
  if (d.rotate) {
    if (d.rotate === "reset") meshViewer.reset(); else meshViewer.rotate(d.rotate);
  }
  if (d.do === "new" || button.id === "new-fork") openEditor();
  if (d.do === "inspect-git") {
    gitTarget = find(selected)?.ref || "";
    setView("git");
  }
  if (d.do === "select-files") {
    const all = git.changes.every(file => marked.has(file.path));
    marked.clear();
    if (!all) git.changes.forEach(file => marked.add(file.path));
    renderGit();
  }
  if (button.id === "sync") refresh();
  if (button.id === "export") {
    const blob = new Blob([JSON.stringify(records(),null,2)+"\n"],{type:"application/json"});
    const url = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = "rover-design-branches.json";
    a.click();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
  }
});
document.addEventListener("change", event => {
  const el = event.target;
  if (el.dataset.compare) {
    const id = el.dataset.compare;
    if (el.checked) compare.add(id); else compare.delete(id);
    renderCompare();
    document.querySelector(`[data-compare="${CSS.escape(id)}"]`)?.focus();
  }
  if (el.dataset.file) {
    if (el.checked) marked.add(el.dataset.file); else marked.delete(el.dataset.file);
  }
  if (el.id === "merge-target") gitTarget = el.value;
  if (el.id === "remote") gitRemote = el.value;
});
document.addEventListener("input", event => {
  if (event.target.closest("#commit-form") && event.target.name === "message") commitDraft = event.target.value;
});
document.addEventListener("submit", async event => {
  if (event.target.id !== "commit-form") return;
  event.preventDefault();
  const message = new FormData(event.target).get("message");
  try { await action({action:"commit",message}); commitDraft = ""; renderGit(); } catch { /* See Git output. */ }
});
$("#branch-search").addEventListener("input",event => {
  renderGraph();
  const first = $("#branch-graph .branch-card:not(.ancestor)");
  if (event.target.value.trim() && first) revealBranch(first.dataset.branch);
  else $("#branch-graph").scrollTo(0,0);
});
$("#graph-mode").addEventListener("click",() => {
  showVersions = !showVersions;
  $("#branch-graph").scrollTo(0,0);
  renderGraph();
  renderInspector();
});
$("#refresh-fusion").addEventListener("click",() => fusionJob({action:"refresh-fusion"}));
const graphViewport = $("#branch-graph");
graphViewport.addEventListener("scroll",updateGraphControls,{passive:true});
new ResizeObserver(updateGraphControls).observe(graphViewport);
for (const [id,direction] of [["graph-back",-1],["graph-next",1]]) {
  $(`#${id}`).addEventListener("click",() => graphViewport.scrollBy({left:direction*Math.max(206,graphViewport.clientWidth*.75)}));
}
render();
refresh();
