"""Run Explorer first, then python qa/browser.py http://127.0.0.1:3987/"""
import os, sys
from playwright.sync_api import sync_playwright
with sync_playwright() as pw:
 b=pw.chromium.launch(executable_path=os.getenv("CHROME") or None)
 p=b.new_page(viewport={"width":1320,"height":940})
 p.set_default_timeout(45000)
 errors=[]
 p.on("pageerror",lambda e:errors.append(str(e)))
 p.on("console",lambda m: print(m.text[:200]) if m.type=='error' else None)
 p.goto(sys.argv[1] if len(sys.argv)>1 else 'http://127.0.0.1:3987/')
 def wait(expr):
  try:p.wait_for_function("()=>{const m=window.Bloomr?.instances.get('map');return m?.ready && !m.busy && ("+expr+")}")
  except Exception:
   print(p.locator("body").inner_text()[-900:])
   print(errors)
   raise
 def click(id):p.locator('#'+id).click();p.wait_for_timeout(400)
 def setinput(id,val):
  p.evaluate("([i,v])=>Shiny.setInputValue(i,v,{priority:'event'})",[id,val])
  p.wait_for_timeout(450)
 def case(i,expr):
  click("example-trigger")
  p.get_by_text(__import__("re").compile("^"+str(i)+r"\s+")).filter(visible=True).last.click()
  wait(expr);print("PASS",i)
 wait("m.stateId==='nj' && m.config.localOrigin==='expanded'")
 click('display-tab-split')
 click('sections-tab-examples')
 case(25,"m.countyExpanded && m.config.palette?.midpoint===0")
 if os.getenv('CAPTURE'):p.screenshot(path='/tmp/scale.png')
 case(26,"m.config.palette?.labels?.length===3")
 case(29,"m.config.colorMode==='override'")
 case(32,"m.stateId==='custom' && m.counties.length===24")
 case(33,"m.stateId==='custom' && m.counties.length===4")
 case(34,"m.config.duration===470 && m.config.bloomSpread===1.1")
 case(35,"m.localExpanded && m.locals.length===70")
 click('replay');wait("m.localExpanded && m.locals.length===70")
 case(36,"m.config.palette?.limits?.[1]===100")
 click('values');wait("m.values.get('34003')===5 && m.config.palette.limits[1]===100")
 click('limits');wait("m.config.palette.limits[1]===120")
 print('PASS proxy')
 click('sections-tab-data')
 wait("m.values.get('34003')===957736")
 p.locator('.tune summary').click()
 click('palette-trigger')
 p.get_by_text("viridis",exact=True).filter(visible=True).first.click()
 wait("m.config.palette?.name==='viridis'")
 p.locator('label:has(#opened)').click()
 wait('m.countyExpanded')
 print('PASS palette and open')
 click('sections-tab-custom')
 wait("m.stateId==='custom'")
 p.locator('label:has(#flat)').click()
 wait('m.counties.length===24')
 click('sections-tab-explore')
 setinput("state","ca")
 wait("m.stateId==='ca' && m.counties.length===58")
 p.set_viewport_size({'width':390,'height':844});p.wait_for_timeout(800)
 assert p.evaluate('document.documentElement.scrollWidth')<=390
 assert not errors,errors
 print('PASS custom, California, mobile')
 b.close()
