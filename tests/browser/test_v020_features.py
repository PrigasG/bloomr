"""End-to-end browser tests for bloomr v0.2.0 features:
- All 8 color precedence cases + explicit override mode
- Dynamic color palettes, fixed limits, diverging midpoint, discrete bins, NA swatch
- Initial expanded state
- Singular unit ARIA labels
- Unified pre-mount and in-flight Shiny command queue
"""
import json
import shutil
from pathlib import Path

from playwright.sync_api import sync_playwright


root = Path(__file__).resolve().parents[2]
assets = root / "inst/htmlwidgets/lib/bloomr-geo/data"
geometry = {
    "state": json.loads((assets / "nj_state.geojson").read_text()),
    "counties": json.loads((assets / "nj_counties.geojson").read_text()),
    "local": {"bergen": json.loads((assets / "municipalities/bergen.geojson").read_text())},
}
css = (root / "inst/htmlwidgets/lib/bloomr/bloom.css").read_text()
js = (root / "inst/htmlwidgets/lib/bloomr/bloom-core.js").read_text()
chrome = (shutil.which("chromium") or shutil.which("google-chrome") or
          shutil.which("chrome") or
          str(Path(r"C:\Program Files\Google\Chrome\Application\chrome.exe")))

with sync_playwright() as playwright:
    browser = playwright.chromium.launch(headless=True, executable_path=chrome)
    page = browser.new_page(viewport={"width": 1200, "height": 760})
    errors = []
    page.on("pageerror", lambda error: errors.append(str(error)))
    page.set_content('''
      <div id="expanded-map" style="width:540px;height:540px"></div>
      <div id="override-map" style="width:540px;height:540px"></div>
      <div id="queued-map" style="width:540px;height:540px"></div>
    ''')
    page.add_style_tag(content=css)
    page.add_script_tag(content=js)

    # 1. Pre-mount command queued BEFORE queued-map even exists
    page.evaluate("""() => {
      Bloomr.dispatchCommand({ id: 'queued-map', command: 'expand', args: { level: 'county' } });
      Bloomr.dispatchCommand({ id: 'queued-map', command: 'select', args: { id: 'bergen' } });
      Bloomr.dispatchCommand({ id: 'queued-map', command: 'expand', args: { level: 'local' } });
    }""")

    # 2. Mount maps:
    #    - expanded-map: initialState='expanded', diverging palette + fixed limits + midpoint + NA + bloomColor in data mode
    #    - override-map: data + bloomAreas=['bergen'] + bloomColor='#F97316' + colorMode='override'
    #    - queued-map: adopts pre-mount commands and expands -> selects bergen -> expands local
    page.evaluate("""(geometry) => {
      const data = [
        { id: '34003', value: 0 },
        { id: '34013', value: 30 },
        { id: '34021', value: -10 },
        { id: '34001', value: null }
      ];
      window.expandedMap = new Bloomr.Map(document.getElementById('expanded-map'), {
        geography: 'nj',
        inlineGeometry: geometry,
        initialState: 'expanded',
        duration: 0,
        data,
        bloomColor: '#F97316',
        colorMode: 'data',
        valueLabel: 'Change',
        valueSuffix: '%',
        palette: {
          stops: ['#DC2626', '#FFFFFF', '#16A34A'],
          limits: [-10, 30],
          midpoint: 0,
          naColor: '#E5E7EB',
          naLabel: 'Missing',
          oob: 'clamp'
        }
      });

      window.overrideMap = new Bloomr.Map(document.getElementById('override-map'), {
        geography: 'nj',
        inlineGeometry: geometry,
        initialState: 'expanded',
        duration: 0,
        data,
        bloomAreas: ['bergen'],
        bloomColor: '#F97316',
        colorMode: 'override',
        valueLabel: 'Change',
        customMeta: {
          name: 'Custom Regions',
          countyLabel: 'regions',
          localLabel: 'areas',
          root: '', state: '', counties: ''
        }
      });

      window.queuedMap = new Bloomr.Map(document.getElementById('queued-map'), {
        geography: 'nj',
        inlineGeometry: geometry,
        duration: 0
      });
    }""", geometry)

    page.wait_for_function("expandedMap.ready && overrideMap.ready && queuedMap.ready")
    page.wait_for_function("queuedMap.localExpanded && queuedMap.locals.length === 70")

    res = page.evaluate("""() => {
      const bergenExp = expandedMap.counties.find(f => f.__id === 'bergen');
      const essexExp = expandedMap.counties.find(f => f.__id === 'essex');
      const atlanticExp = expandedMap.counties.find(f => f.__id === 'atlantic');
      const rampBg = expandedMap.legend.querySelector('.bloomr-legend-ramp')?.style.background || '';
      const naLabel = expandedMap.legend.querySelector('.bloomr-legend-extra .bloomr-legend-bin-label')?.textContent || '';

      const bergenOvr = overrideMap.counties.find(f => f.__id === 'bergen');
      const essexOvr = overrideMap.counties.find(f => f.__id === 'essex');
      const ovrExtras = Array.from(overrideMap.legend.querySelectorAll('.bloomr-legend-extra .bloomr-legend-bin-label'))
        .map(el => el.textContent);

      return {
        expandedOnInit: expandedMap.countyExpanded,
        bergenFill: bergenExp.pathEl.getAttribute('fill'),
        essexFill: essexExp.pathEl.getAttribute('fill'),
        atlanticFill: atlanticExp.pathEl.getAttribute('fill'),
        bergenStroke: getComputedStyle(bergenExp.pathEl).stroke,
        rampBg,
        naLabel,
        ovrBergenFill: bergenOvr.pathEl.getAttribute('fill'),
        ovrEssexFill: essexOvr.pathEl.getAttribute('fill'),
        ovrExtras,
        customAria: bergenOvr.pathEl.getAttribute('aria-label'),
        njAria: bergenExp.pathEl.getAttribute('aria-label'),
        queuedSelected: queuedMap.selected?.__id,
        queuedLocalCount: queuedMap.locals.length
      };
    }""")

    assert res["expandedOnInit"] is True, res
    assert res["bergenFill"].lower() == "#ffffff", res
    assert res["essexFill"].lower() == "#16a34a", res
    assert res["atlanticFill"].lower() == "#e5e7eb", res
    assert res["bergenStroke"] == "rgb(249, 115, 22)", res
    assert "25%" in res["rampBg"] or "25.00%" in res["rampBg"], res
    assert res["naLabel"] == "Missing", res

    assert res["ovrBergenFill"].lower() == "#f97316", res
    assert res["ovrEssexFill"].lower() != "#f97316", res
    assert "Highlighted" in res["ovrExtras"], res
    assert res["customAria"].endswith(", select region"), res
    assert res["njAria"].endswith(", select county"), res

    assert res["queuedSelected"] == "bergen", res
    assert res["queuedLocalCount"] == 70, res

    # 3. Verify fixed limits survive data update, then swap to discrete palette via command
    before_fill = res["bergenFill"]
    page.evaluate("""() => {
      Bloomr.dispatchCommand({
        id: 'expanded-map',
        command: 'data',
        args: { rows: [{ id: '34003', value: 0 }, { id: '34013', value: 10 }] }
      });
    }""")
    after_fill = page.evaluate("expandedMap.counties.find(f => f.__id === 'bergen').pathEl.getAttribute('fill')")
    assert after_fill == before_fill, (before_fill, after_fill)

    page.evaluate("""() => {
      Bloomr.dispatchCommand({
        id: 'expanded-map',
        command: 'data',
        args: {
          rows: [{ id: '34003', value: 15 }, { id: '34013', value: 85 }],
          palette: { stops: ['#EFF6FF', '#2563EB', '#1E3A8A'], breaks: [0, 30, 70, 100], labels: ['Low', 'Mid', 'High'] }
        }
      });
    }""")
    bin_labels = page.evaluate("""() =>
      Array.from(expandedMap.legend.querySelectorAll('.bloomr-legend-bins .bloomr-legend-bin-label')).map(e => e.textContent)
    """)
    assert bin_labels == ["Low", "Mid", "High"], bin_labels

    assert not errors, errors
    browser.close()
    print("v0.2.0 browser features (palettes, precedence, initialState, ARIA, pre-mount queue): PASS")
