"""Run python qa/settings.py URL against the running Explorer."""
import os, sys
from playwright.sync_api import sync_playwright
with sync_playwright() as pw:
    b=pw.chromium.launch(executable_path=os.getenv('CHROME') or None)
    p=b.new_page(viewport=dict(width=1340,height=980))
    p.set_default_timeout(18000)
    errors=[]
    p.on("pageerror",lambda e: (errors.append(str(e)),print(str(e))))
    p.goto(sys.argv[1] if len(sys.argv)>1 else 'http://127.0.0.1:3987/')
    def wait(x):
        p.wait_for_function("()=>{const m=window.Bloomr?.instances.get('map');return m?.ready&&!m.busy&&("+x+")}")
    def click(x):
        p.locator(x).first.click()
        p.wait_for_timeout(300)
    def change(d,expected):
        print('Testing',d,flush=True)
        p.evaluate("d=>Object.entries(d).forEach(([k,v])=>Shiny.setInputValue(k,v,{priority:'event'}))",d)
        wait("m===window.original && m.countyExpanded && ("+expected+")")
    wait("document.querySelector('#stage').dataset.mode==='split'")
    assert p.locator('#snippet').is_visible() and p.locator('#map').is_visible()
    click('#expand')
    wait("m.countyExpanded")
    p.evaluate("""()=>{const m=window.original=Bloomr.instances.get('map');m.zoom(1.25);
        m.select('bergen');m.manualCounty.set('bergen',{x:21,y:14});m._renderNode(m.selected,1)}""")
    click('#sections-tab-appearance')
    click('label:has(#frame)')
    wait("m===original && m.el.dataset.bloomAppearance==='card'")
    click('label:has(#dots)')
    wait("m.dotLayer.style.display==='none'")
    click('label:has(#connectors)')
    wait("m.selected.trail.style.display==='none'")
    change(dict(labels='all',theme='dark'),"m.el.dataset.bloomTheme==='dark' && m.config.labels==='all'")
    change(dict(controls=True,overview=False,drag=False,duration=810),"!m.shell.querySelector('.bloomr-toolbar').hidden && m.refLayer.style.display==='none' && m.config.duration===810 && !m.config.draggable")
    change(dict(styleLines=True,styleLinks=True,dot_size=7,pattern='dashed'),"m.selected.dot.getAttribute('r')==='7' && m.el.style.getPropertyValue('--bloom-connector-dash')==='8 5'")
    change(dict(styleLines=False,styleLinks=False,drag=True,controls=False),"m.config.draggable && !m.config.controls && !m.el.style.getPropertyValue('--bloom-parent-outline-width')")
    change(dict(areas=['bergen','camden']),"m.counties.filter(f=>f.__bloom).length===2")
    wait("m.selected.__id==='bergen' && m.camera.k===1.25 && m.manualCounty.get('bergen').x===21")
    change(dict(zoom=1.6),"m.camera.k===1.6")
    p.evaluate("original.expandLocal()")
    wait('m.localExpanded && m.locals.length===70')
    change(dict(local=False,dots=True,origin='original'),"m.localExpanded && m.localRefLayer.style.display==='none' && m.localBaseShift.x===0 && m.config.dots")
    click('#sections-tab-data')
    wait("m.values.get('34003')===957736")
    p.evaluate("window.original=Bloomr.instances.get('map')")
    click('label:has(#opened)')
    wait('m===original && m.countyExpanded')
    change(dict(metric='births',legend=False,tips=False),"m.values.get('34003')!==957736 && !m.config.showLegend && !m.tooltipDetails.size")
    change(dict(metric='population',legend=True,tips=True),"m.values.get('34003')===957736 && m.config.showLegend && m.tooltipDetails.size===21")
    click('#sections-tab-custom')
    wait("m.stateId==='custom' && m.countyExpanded && m.values.size===24")
    p.evaluate("window.original=Bloomr.instances.get('map')")
    change(dict(value='__none__'),"m.values.size===0")
    change(dict(value='rate'),"m.values.size===24")
    # Measure alignment against the visible dropdown button, not its label.
    click('#sections-tab-data')
    wait("m.stateId==='nj'")
    def aligned(trigger,row):
        p.wait_for_timeout(250)
        y=p.locator(trigger).bounding_box()
        mid=y['y']+y['height']/2
        for node in p.locator(row+' .aligned-control label, '+row+' .aligned-control a, '+row+' #lesson').all():
            rect=node.bounding_box()
            assert abs(rect['y']+rect['height']/2-mid) <= 3,(trigger,rect,y)
    aligned('#metric-trigger','.data-row')
    p.screenshot(path='/tmp/aligned-data.png')
    click('#sections-tab-examples')
    wait("m.stateId==='nj'")
    aligned('#example-trigger','.example-row')
    p.screenshot(path='/tmp/aligned-examples.png')
    p.set_viewport_size(dict(width=390,height=844))
    p.reload()
    wait("document.querySelector('#stage').dataset.mode==='split'")
    assert p.locator('#snippet').is_visible() and p.locator('#map').is_visible()
    assert p.locator('#snippet').bounding_box()['y']>p.locator('#map').bounding_box()['y']
    assert p.evaluate('document.documentElement.scrollWidth')<=390
    assert not errors,errors
    print('PASS desktop and mobile Split, display, layout, local detail, data, custom indicators and alignment')
    b.close()
