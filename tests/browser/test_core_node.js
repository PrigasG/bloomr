// Run with: node tests/browser/test_core_node.js
// Pure JavaScript unit checks. Interactive browser tests are separate.
const fs = require('fs');
const vm = require('vm');
const assert = require('assert');
const path = require('path');

const source = fs.readFileSync(path.join(__dirname, '../../inst/htmlwidgets/lib/bloomr/bloom-core.js'), 'utf8');
const exposed = source.replace(
  '})(window);',
  'global.__bloomTests = { geometryInfo, computeGeographicExpansion, makeProjection, interpolateStops, buildCssGradient, singularLabel, normalizeHex }; })(window);'
);

// Minimal DOM mock so we can also test legend DOM and command queue behavior.
function makeEl(tag) {
  const attrs = {};
  const styleProps = {};
  const children = [];
  const el = {
    tagName: tag,
    className: '',
    textContent: '',
    hidden: false,
    dataset: {},
    children,
    style: {
      setProperty(k, v) { styleProps[k] = v; },
      removeProperty(k) { delete styleProps[k]; },
      getPropertyValue(k) { return styleProps[k] || ''; },
      _props: styleProps
    },
    setAttribute(k, v) { attrs[k] = String(v); },
    getAttribute(k) { return attrs[k]; },
    appendChild(child) { children.push(child); return child; },
    replaceChildren() { children.length = 0; },
    addEventListener() {},
    removeEventListener() {},
    classList: { add() {}, remove() {}, toggle() {} },
    querySelector() { return null; }
  };
  return el;
}

const window = {};
const document = {
  addEventListener() {},
  createElement: tag => makeEl(tag),
  createElementNS: (_ns, tag) => makeEl(tag)
};
const context = { window, document, console, Map, URL, Set, Number, Math, performance };
vm.runInNewContext(exposed, context);

const tests = context.window.__bloomTests;
const f = (id, x, y) => ({
  type: 'Feature', properties: { id, geoid: id, name: id },
  geometry: { type: 'Polygon', coordinates: [[[x, y], [x + 1, y], [x + 1, y + 1], [x, y + 1], [x, y]]] }
});

// 1. Deterministic layout
const fsample = [f('n1', 0, 0), f('n2', 2, 0), f('n3', 0, 2)];
const project = tests.makeProjection(fsample);
const prepared = fsample.map(x => {
  const info = tests.geometryInfo(x, project);
  return { __centroid: info.center, __bounds: info.bounds };
});
const expand = () => {
  const nodes = prepared.map(x => ({ __centroid: x.__centroid, __bounds: x.__bounds }));
  tests.computeGeographicExpansion(nodes, [500, 360], {
    scale: 1.5, radialKick: 10, gap: 5, iterations: 8, cleanupIterations: 3, offsetProperty: '__baseCountyOffset'
  });
  return nodes.map(x => x.__baseCountyOffset);
};
assert.deepEqual(expand(), expand(), 'geographic expansion remains deterministic');

// 2. ARIA singular unit labels
assert.strictEqual(tests.singularLabel('counties'), 'county');
assert.strictEqual(tests.singularLabel('municipalities'), 'municipality');
assert.strictEqual(tests.singularLabel('subdivisions'), 'subdivision');
assert.strictEqual(tests.singularLabel('regions'), 'region');
assert.strictEqual(tests.singularLabel('areas'), 'area');

// 3. Hex normalization, multi-stop interpolation, and asymmetric midpoint CSS gradient
assert.strictEqual(tests.normalizeHex('#f90'), '#FF9900');
assert.strictEqual(tests.interpolateStops(['#000000', '#FFFFFF'], 0), '#000000');
assert.strictEqual(tests.interpolateStops(['#000000', '#FFFFFF'], 1), '#ffffff');
assert.strictEqual(tests.interpolateStops(['#DC2626', '#FFFFFF', '#16A34A'], 0.5), '#ffffff');
const asymGrad = tests.buildCssGradient(['#DC2626', '#FFFFFF', '#16A34A'], 25);
assert.ok(asymGrad.includes('#ffffff 25.00%'), 'diverging midpoint sits at exact 25% stop');

// 4. Legends, formatting, camera, keyboard, and selective bloom
const map = Object.create(context.window.Bloomr.Map.prototype);
map.el = makeEl('div');
map.styleProperties = [];
map.visualStyle = {};
map.colorScales = { county: null, local: null };
map.counties = [{ __id: 'north', __geoid: 'north', __bloom: true }, { __id: 'south', __geoid: 'south', __bloom: true }];
map.locals = [{ __id: 'N1', __geoid: 'N1', __bloom: true }, { __id: 'N2', __geoid: 'N2', __bloom: true }];
map.values = new Map([['north', 100], ['south', 200], ['N1', 10], ['N2', 20]]);
map.config = { valueSuffix: '%', colorMode: 'data', showLegend: true, theme: 'light' };
map.localExpanded = false;
assert.deepEqual(Array.from(map._legendValues()), [100, 200]);
map.localExpanded = true;
assert.deepEqual(Array.from(map._legendValues()), [10, 20]);
map.localExpanded = false;
assert.strictEqual(map._formatValue(10), '10%');

map.config.mapZoom = 1.5;
map._resetCamera();
assert.strictEqual(map.camera.k, 1.5);
assert.strictEqual(map.camera.x, -250);
assert.strictEqual(map.camera.y, -180);

map.legend = makeEl('div');
map.config.showLegend = false;
map._updateLegend();
assert.strictEqual(map.legend.children.length, 0, 'hidden legend clears existing content');

const json = JSON.stringify({ type: 'FeatureCollection', features: [fsample[0]] });
assert.strictEqual(map._readGeometry(json).features.length, 1);

const county = map.counties[0];
let selected = 0, expanded = 0;
map.busy = false;
map.countyExpanded = true;
map.localExpanded = false;
map.config.maxLevel = 'local';
map.selected = null;
map.select = () => { map.selected = county; selected += 1; };
map.expandLocal = () => { expanded += 1; };
const key = { key: 'Enter', preventDefault() {} };
map._regionKeydown(key, county, 'county');
map._regionKeydown(key, county, 'county');
assert.strictEqual(selected, 1, 'first Enter selects the focused county');
assert.strictEqual(expanded, 1, 'second Enter blooms its local geography');

// 5. Selective bloom matching & non-mutation of source geometry
map.project = project;
map.config.bloomAreas = ['3400352320'];
const stray = { ...fsample[0], properties: { id: '320', geoid: '3400347700', name: 'Other area' } };
const picked = { ...fsample[0], properties: { id: '302', geoid: '3400352320', name: 'Chosen area' } };
const preparedStray = map._prepare(stray, 'county');
const preparedPicked = map._prepare(picked, 'county');
assert.strictEqual(preparedStray.__bloom, false, 'other GEOIDs do not match by substring');
assert.strictEqual(preparedPicked.__bloom, true, 'chosen GEOID matches exactly');
assert.strictEqual(picked.__bloom, undefined, 'source geometry remains unmodified');

// 6. All 8 color precedence combinations + override mode
function makePrecedenceMap({ hasData, selective, bloomColor, colorMode = 'data', explicitOutline = null }) {
  const m = Object.create(context.window.Bloomr.Map.prototype);
  m.el = makeEl('div');
  m.styleProperties = [];
  m.visualStyle = explicitOutline ? { bloom_outline_color: explicitOutline } : {};
  m.legend = makeEl('div');
  m.colorScales = { county: null, local: null };
  m.counties = [
    { __id: 'a', __geoid: 'a', __bloom: true },
    { __id: 'b', __geoid: 'b', __bloom: !selective }
  ];
  m.locals = [];
  m.localExpanded = false;
  m.values = hasData ? new Map([['a', 10], ['b', 90]]) : new Map();
  m.config = {
    theme: 'light', showLegend: true, valueLabel: 'Rate', valueSuffix: '%',
    bloomColor: bloomColor || null, colorMode, palette: null
  };
  m._rebuildColorScale('county');
  m._applyBloomOutlineHighlight();
  m._updateLegend();
  return m;
}

// 1-4: No data
let pm = makePrecedenceMap({ hasData: false, selective: false, bloomColor: null });
assert.strictEqual(pm.legend.children.length, 0);
pm = makePrecedenceMap({ hasData: false, selective: true, bloomColor: null });
assert.strictEqual(pm.legend.children.length, 0);
pm = makePrecedenceMap({ hasData: false, selective: false, bloomColor: '#F97316' });
assert.strictEqual(pm._color(pm.counties[0], 'county', 0), '#F97316');
assert.strictEqual(pm._color(pm.counties[1], 'county', 1), '#F97316');
assert.strictEqual(pm.legend.children.length, 0);
pm = makePrecedenceMap({ hasData: false, selective: true, bloomColor: '#F97316' });
assert.strictEqual(pm._color(pm.counties[0], 'county', 0), '#F97316');
assert.notStrictEqual(pm._color(pm.counties[1], 'county', 1), '#F97316');

// 5-8: With numeric data (default color_mode = "data" preserves numeric fills!)
pm = makePrecedenceMap({ hasData: true, selective: false, bloomColor: null });
assert.ok(pm.legend.children.length > 0, 'numeric scale shows legend');
pm = makePrecedenceMap({ hasData: true, selective: true, bloomColor: null });
assert.ok(pm.legend.children.length > 0);
pm = makePrecedenceMap({ hasData: true, selective: false, bloomColor: '#F97316' });
assert.notStrictEqual(pm._color(pm.counties[0], 'county', 0), '#F97316', 'data fill preserved by default');
assert.strictEqual(pm.el.style.getPropertyValue('--bloom-bloom-outline-color'), '#F97316', 'outline highlighted');
assert.ok(pm.legend.children.length > 0, 'numeric legend stays visible');
pm = makePrecedenceMap({ hasData: true, selective: true, bloomColor: '#F97316' });
assert.notStrictEqual(pm._color(pm.counties[0], 'county', 0), '#F97316', 'selective data fill preserved');
assert.strictEqual(pm.el.style.getPropertyValue('--bloom-bloom-outline-color'), '#F97316');

// Explicit style$bloom_outline_color wins over bloom_color outline
pm = makePrecedenceMap({ hasData: true, selective: false, bloomColor: '#F97316', explicitOutline: '#1D4ED8' });
assert.strictEqual(pm.el.style.getPropertyValue('--bloom-bloom-outline-color'), '', 'explicit style outline not overwritten');

// Explicit color_mode = "override"
pm = makePrecedenceMap({ hasData: true, selective: false, bloomColor: '#F97316', colorMode: 'override' });
assert.strictEqual(pm._color(pm.counties[0], 'county', 0), '#F97316');
assert.strictEqual(pm.legend.children.length, 0, 'all-overridden suppresses incompatible numeric legend');

pm = makePrecedenceMap({ hasData: true, selective: true, bloomColor: '#F97316', colorMode: 'override' });
assert.strictEqual(pm._color(pm.counties[0], 'county', 0), '#F97316', 'override paints chosen area');
assert.notStrictEqual(pm._color(pm.counties[1], 'county', 1), '#F97316', 'unmoved area keeps data color');
assert.ok(pm.legend.children.length > 0, 'partial override keeps legend');
const extra = pm.legend.children.find(c => c.className === 'bloomr-legend-extra');
assert.ok(extra && extra.children.some(r => r.children[1].textContent === 'Highlighted'), 'partial override adds Highlighted swatch');

// 7. Color scale engine: fixed limits, midpoint, OOB, NA, constant values, discrete bins
const cm = makePrecedenceMap({ hasData: true, selective: false, bloomColor: null });
cm.counties = [
  { __id: 'lo', __geoid: 'lo', __bloom: true },
  { __id: 'mid', __geoid: 'mid', __bloom: true },
  { __id: 'hi', __geoid: 'hi', __bloom: true },
  { __id: 'oob', __geoid: 'oob', __bloom: true },
  { __id: 'na', __geoid: 'na', __bloom: true }
];
cm.values = new Map([['lo', -10], ['mid', 0], ['hi', 30], ['oob', 50], ['na', null]]);
cm.config.palette = {
  stops: ['#DC2626', '#FFFFFF', '#16A34A'],
  limits: [-10, 30],
  midpoint: 0,
  naColor: '#E5E7EB',
  naLabel: 'Missing',
  oob: 'clamp'
};
cm._rebuildColorScale('county');
cm._updateLegend();
assert.strictEqual(cm._color(cm.counties[0], 'county', 0), '#dc2626');
assert.strictEqual(cm._color(cm.counties[1], 'county', 1), '#ffffff', 'asymmetric midpoint maps to center stop');
assert.strictEqual(cm._color(cm.counties[2], 'county', 2), '#16a34a');
assert.strictEqual(cm._color(cm.counties[3], 'county', 3), '#16a34a', 'oob clamp maps to upper endpoint');
assert.strictEqual(cm._color(cm.counties[4], 'county', 4), '#E5E7EB', 'NA uses custom naColor');
const naRow = cm.legend.children.find(c => c.className === 'bloomr-legend-extra');
assert.ok(naRow && naRow.children[0].children[1].textContent === 'Missing', 'NA swatch shown automatically');

// OOB = "na"
cm.config.palette.oob = 'na';
cm._rebuildColorScale('county');
assert.strictEqual(cm._color(cm.counties[3], 'county', 3), '#E5E7EB', 'oob=na treats out-of-range as missing');

// Fixed limits persist across updateValues
cm.config.palette = { stops: ['#000000', '#FFFFFF'], limits: [0, 100], oob: 'clamp' };
cm.values = new Map([['lo', 50]]);
cm._rebuildColorScale('county');
const fixed50 = cm._color(cm.counties[0], 'county', 0);
cm.values = new Map([['lo', 50], ['mid', 60]]);
cm._rebuildColorScale('county');
assert.strictEqual(cm._color(cm.counties[0], 'county', 0), fixed50, 'fixed limits keep identical color across updates');

// Constant numeric values (min === max)
cm.config.palette = null;
cm.values = new Map([['lo', 42], ['mid', 42]]);
cm._rebuildColorScale('county');
assert.strictEqual(cm._color(cm.counties[0], 'county', 0), cm._color(cm.counties[1], 'county', 1));
assert.ok(/^#[0-9a-f]{6}$/i.test(cm._color(cm.counties[0], 'county', 0)));

// Dark theme default NA color
cm.config.theme = 'dark';
cm.values = new Map([['lo', 10], ['na', null]]);
cm._rebuildColorScale('county');
assert.strictEqual(cm._color(cm.counties[4], 'county', 4), '#334155', 'dark mode uses subtle dark NA color');

// Discrete breaks + custom labels
cm.config.theme = 'light';
cm.config.palette = {
  stops: ['#EFF6FF', '#2563EB', '#1E3A8A'],
  breaks: [0, 20, 50, 100],
  labels: ['Low', 'Medium', 'High'],
  oob: 'clamp'
};
cm.values = new Map([['lo', 5], ['mid', 35], ['hi', 80]]);
const discreteScale = cm._rebuildColorScale('county');
cm._updateLegend();
assert.strictEqual(discreteScale.bins.length, 3);
assert.strictEqual(cm._color(cm.counties[0], 'county', 0), discreteScale.bins[0].color);
assert.strictEqual(cm._color(cm.counties[1], 'county', 1), discreteScale.bins[1].color);
assert.strictEqual(cm._color(cm.counties[2], 'county', 2), discreteScale.bins[2].color);
const binsEl = cm.legend.children.find(c => c.className === 'bloomr-legend-bins');
assert.strictEqual(binsEl.children.length, 3, 'discrete legend renders 3 bin rows');
assert.strictEqual(binsEl.children[1].children[1].textContent, 'Medium');

// 8. Selective bloom node rendering
const attrs = {};
const node = {
  __id: 'north', __level: 'county', __centroid: [20, 30],
  __baseCountyOffset: { x: 80, y: 40 }, __bloom: false,
  pathEl: { setAttribute(k, v) { attrs[`path.${k}`] = v; } },
  trail: { setAttribute(k, v) { attrs[`trail.${k}`] = v; }, style: {} },
  dot: { setAttribute(k, v) { attrs[`dot.${k}`] = v; }, style: {} }
};
map.config.dots = map.config.connectors = true;
map.manualCounty = new Map();
map._renderNode(node, 1);
assert.strictEqual(attrs['path.transform'], 'translate(0,0)', 'unselected area remains on the parent map');
assert.strictEqual(attrs['path.opacity'], 1, 'unselected area stays visible');
assert.strictEqual(attrs['trail.opacity'], 0, 'unselected area has no connector');
assert.strictEqual(attrs['dot.opacity'], 0, 'unselected area has no origin dot');
node.__bloom = true;
map._renderNode(node, 1);
assert.strictEqual(attrs['path.transform'], 'translate(80,40)', 'chosen area blooms');
assert.strictEqual(attrs['trail.opacity'], .75);
assert.strictEqual(attrs['dot.opacity'], .85);

// 9. Unified Shiny command queue (pre-mount + pre-ready + coalescing + destroy isolation)
const { dispatchCommand, pendingById, instances } = context.window.Bloomr;
pendingById.clear();
instances.clear();

// Commands arriving BEFORE widget instance exists
dispatchCommand({ id: 'late-map', command: 'expand', args: { level: 'county' } });
dispatchCommand({ id: 'late-map', command: 'bloom', args: { bloomScale: 1.2 } });
dispatchCommand({ id: 'late-map', command: 'bloom', args: { bloomSpread: 1.3 } });
dispatchCommand({ id: 'late-map', command: 'select', args: { id: 'bergen' } });
assert.strictEqual(pendingById.get('late-map').length, 3, 'consecutive bloom commands coalesce while preserving FIFO order');
assert.deepEqual(pendingById.get('late-map')[1].args, { bloomScale: 1.2, bloomSpread: 1.3 });

// Simulate widget mounting & adopting pre-mount queue, then becoming ready
const log = [];
const queuedMap = Object.create(context.window.Bloomr.Map.prototype);
queuedMap.id = 'late-map';
queuedMap.el = makeEl('div');
queuedMap.currentAnimation = null;
queuedMap.destroyed = false;
queuedMap.ready = false;
queuedMap.busy = false;
queuedMap.loadingLocal = false;
queuedMap.drag = null;
queuedMap.commandQueue = pendingById.get('late-map').slice();
pendingById.delete('late-map');
instances.set('late-map', queuedMap);
queuedMap._executeCommand = (cmd, args) => {
  log.push({ cmd, args });
  if (cmd === 'expand') queuedMap.busy = true;
};

// Command sent while still not ready stays queued
dispatchCommand({ id: 'late-map', command: 'reset', args: {} });
assert.strictEqual(log.length, 0, 'nothing executes before ready');

// Ready flips true -> executes expand, pauses because busy=true
queuedMap.ready = true;
queuedMap._drainCommandQueue();
assert.strictEqual(log.length, 1);
assert.strictEqual(log[0].cmd, 'expand');

// Animation completes -> drains bloom, select, reset in exact order
queuedMap.busy = false;
queuedMap._drainCommandQueue();
assert.deepEqual(log.map(x => x.cmd), ['expand', 'bloom', 'select', 'reset']);

// Destroy clears remaining queued commands and prevents leaks
queuedMap.busy = true;
dispatchCommand({ id: 'late-map', command: 'select', args: { id: 'essex' } });
assert.strictEqual(queuedMap.commandQueue.length, 1);
queuedMap.destroy();
assert.strictEqual(queuedMap.commandQueue.length, 0, 'destroy clears pending queue');
assert.strictEqual(instances.has('late-map'), false);

// Pre-mount queue is bounded so orphaned widget IDs cannot grow without limit
for (let i = 0; i < 80; i += 1) {
  dispatchCommand({ id: 'orphan', command: 'select', args: { id: String(i) } });
}
assert.strictEqual(pendingById.get('orphan').length, 50, 'pre-mount queue is capped');
pendingById.clear();

console.log('PASS: layout, color precedence, palettes, legends, ARIA, selective bloom, and unified command queue');
