"""Focus shape, expanded origin, and terminal double-click regressions."""
import json
import os
from pathlib import Path
from playwright.sync_api import sync_playwright

root = Path(__file__).resolve().parents[2]
assets = root / "inst/htmlwidgets/lib/bloomr-geo/data"
read = lambda name: json.loads((assets / name).read_text())
geometry = {
    "state": read("nj_state.geojson"),
    "counties": read("nj_counties.geojson"),
    "local": {"bergen": read("municipalities/bergen.geojson")},
}
chrome = (Path(r"C:\Program Files\Google\Chrome\Application\chrome.exe")
          if os.name == "nt" else Path("/usr/bin/chromium"))
with sync_playwright() as pw:
    browser = pw.chromium.launch(headless=True,
        **({"executable_path": str(chrome)} if chrome.exists() else {}))
    page = browser.new_page(viewport={"width": 1200, "height": 800})
    errors = []
    page.on("pageerror", lambda error: errors.append(str(error)))
    page.set_content('<div id="terminal" style="width:560px;height:550px"></div>'
                     '<div id="full" style="width:560px;height:550px"></div>')
    page.add_style_tag(content=(root / "inst/htmlwidgets/lib/bloomr/bloom.css").read_text())
    page.add_script_tag(content=(root / "inst/htmlwidgets/lib/bloomr/bloom-core.js").read_text())
    page.evaluate("""g => {
      new Bloomr.Map(document.querySelector('#terminal'),
        {geography:'nj', inlineGeometry:g, maxLevel:'county', controls:false, duration:0});
      new Bloomr.Map(document.querySelector('#full'),
        {geography:'nj', inlineGeometry:g, controls:true, duration:0});
    }""", geometry)
    page.wait_for_function("Bloomr.instances.get('terminal').ready && Bloomr.instances.get('full').ready")
    page.evaluate("""() => {
      const m=Bloomr.instances.get('terminal');
      m.svg.dispatchEvent(new MouseEvent('click',{bubbles:true}));
      m.svg.dispatchEvent(new MouseEvent('dblclick',{bubbles:true}));
    }""")
    assert not page.evaluate("Bloomr.instances.get('terminal').countyExpanded")
    page.evaluate("""() => {
      Bloomr.instances.get('terminal').expandCounties();
      Bloomr.instances.get('full').expandCounties();
    }""")
    page.wait_for_function("Bloomr.instances.get('terminal').countyExpanded && !Bloomr.instances.get('terminal').busy")
    page.evaluate("""() => Bloomr.instances.get('terminal').svg
      .dispatchEvent(new MouseEvent('dblclick',{bubbles:true}))""")
    assert page.evaluate("Bloomr.instances.get('terminal').countyExpanded")
    focus = page.evaluate("""() => {
      const p=Bloomr.instances.get('terminal').counties[0].pathEl;
      p.focus(); return {outline:getComputedStyle(p).outlineStyle,
        focus:document.activeElement===p};
    }""")
    assert focus == {"outline": "none", "focus": True}, focus
    page.evaluate("""() => Bloomr.instances.get('terminal').counties[0].pathEl
      .dispatchEvent(new MouseEvent('dblclick',{bubbles:true,cancelable:true}))""")
    page.wait_for_function("!Bloomr.instances.get('terminal').countyExpanded && !Bloomr.instances.get('terminal').busy")
    page.evaluate("""() => {
      const m=Bloomr.instances.get('full'); m.select('bergen'); m.expandLocal();
    }""")
    page.wait_for_function("Bloomr.instances.get('full').localExpanded && !Bloomr.instances.get('full').busy")
    page.locator('#full .bloomr-button[aria-label="Map display options"]').click()
    dots = page.locator('#full .bloomr-display-option').filter(has_text='Origin dots').locator('input')
    dots.uncheck()
    assert page.evaluate("""() => {
      const m=Bloomr.instances.get('full');
      return m.dotLayer.style.display==='none' && m.localDotLayer.style.display==='none'
        && m.shapeLayer.querySelectorAll('.bloomr-county').length>0
        && m.lineLayer.style.display!=='none';
    }""")
    dots.check()
    assert page.evaluate("""() => {
      const m=Bloomr.instances.get('full');
      return m.dotLayer.style.display!== 'none' && m.localDotLayer.style.display!== 'none';
    }""")
    origin = page.evaluate("""() => {
      const m=Bloomr.instances.get('full');
      return {mode:m.config.localOrigin, shift:m.localBaseShift, offset:m._offset(m.selected)};
    }""")
    assert origin["mode"] == "expanded" and origin["shift"] == origin["offset"], origin
    page.evaluate("""() => Bloomr.instances.get('full').locals[0].pathEl
      .dispatchEvent(new MouseEvent('dblclick',{bubbles:true,cancelable:true}))""")
    page.wait_for_function("!Bloomr.instances.get('full').localExpanded && Bloomr.instances.get('full').countyExpanded && !Bloomr.instances.get('full').busy")
    assert not errors, errors
    print("PASS: shape focus, expanded origin, shape-only navigation, and origin-dot toggle")
    browser.close()
