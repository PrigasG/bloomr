"""Run against Explorer with python qa/live-colors.py http://127.0.0.1:3987/"""
import os, sys
from playwright.sync_api import sync_playwright

with sync_playwright() as w:
    b=w.chromium.launch(executable_path=os.environ.get('CHROME') or None)
    p=b.new_page(viewport=dict(width=1360,height=1100))
    p.set_default_timeout(16000)
    errors=[]
    p.on('pageerror',lambda e:errors.append(str(e)))
    p.goto(sys.argv[1] if len(sys.argv)>1 else 'http://127.0.0.1:3987')
    def click(s):
        p.locator(s).first.click()
        p.wait_for_timeout(400)
    def choice(k,n):
        click('#'+k+'-trigger')
        p.get_by_text(n,exact=True).filter(visible=True).first.click()
        p.wait_for_timeout(600)
    click('#sections-tab-explore')
    click('label:has(#individual)')
    click('#display-tab-split')
    for level in ['county','municipality']:
        if level=='municipality':
            choice('view','County to local')
            choice('county','Bergen County')
            p.wait_for_function("()=>{const m=Bloomr.instances.get('map');return m?.ready && m.counties.length===70}")
            p.wait_for_timeout(500)
        click('#areas-trigger')
        for n in [1,2]:
            p.locator('.gt-ms-option:visible').nth(n).click()
            p.wait_for_timeout(400)
        p.keyboard.press('Escape')
        p.wait_for_timeout(700)
        click('#expand')
        p.wait_for_function("()=>{const m=Bloomr.instances.get('map');return m.countyExpanded&&!m.busy}")
        p.evaluate("""()=>{
          window.testMap=Bloomr.instances.get('map');
          const id=document.querySelector('.inks input[type=text]').id.slice(4);
          window.area=testMap.counties.find(f=>f.__geoid===id);
          const path=area.pathEl;
          path.setPointerCapture=()=>{};
          for(const [type,x] of [['pointerdown',10],['pointermove',50],['pointerup',50]])
            path.dispatchEvent(new PointerEvent(type,{pointerId:3,clientX:x,clientY:x,button:0}));
          testMap.select(area.__id,'county');testMap.zoom(1.25);
        }""")
        p.wait_for_timeout(350)
        snapshot="""()=>JSON.stringify([testMap.camera,[...testMap.manualCounty],area.pathEl.getAttribute('transform'),testMap.selected?.__id])"""
        initial=p.evaluate(snapshot)
        assert p.evaluate('testMap.manualCounty.size===1')
        field=p.locator('.inks input[type=text]').first
        for col in ['#BC125A','#087E78','#F97316']:
            field.fill('#A')
            p.wait_for_timeout(400)
            field.fill(col)
            p.wait_for_timeout(850)
            print(level,col,p.evaluate("[testMap===Bloomr.instances.get('map'),area.pathEl.getAttribute('fill'),testMap.countyExpanded]"))
            assert p.evaluate("testMap===Bloomr.instances.get('map') && testMap.countyExpanded")
            assert p.evaluate(snapshot)==initial
            assert p.evaluate("area.pathEl.getAttribute('fill').toUpperCase()")==col
            assert col in p.locator('#snippet').inner_text()
        p.locator('.inks input[type=color]').first.evaluate('''el=>{for(const hex of ['#000099','#008822','#ffbb44']){el.value=hex;el.dispatchEvent(new Event('input',{bubbles:true}))} if(area.pathEl.getAttribute('fill')!=='#ffbb44')throw Error('No immediate preview')}''')
        p.wait_for_timeout(1100)
        assert p.evaluate("testMap===Bloomr.instances.get('map') && testMap.countyExpanded && testMap.selected===area && area.pathEl.getAttribute('fill').toLowerCase()==='#ffbb44'")
        assert p.evaluate(snapshot)==initial
        assert '#ffbb44' in p.locator('#snippet').inner_text().lower()
        print('PASS',level)
    assert not errors,errors
    b.close()
