import asyncio,sys
from playwright.async_api import async_playwright
S={'banner':(1920,960),'social':(1280,640),'cover':(1280,720),'icon':(512,512)}
async def m():
    async with async_playwright() as p:
        b=await p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox'])
        for k,(w,h) in S.items():
            g=await b.new_page(viewport={'width':w,'height':h}); g.on('pageerror',lambda e:print('ERR',e)); await g.goto(f'file://{__import__("os").path.abspath("art.html")}?k={k}'); await g.wait_for_timeout(500)
            n={'social':'social-preview'}.get(k,k)
            if k=='icon': await g.screenshot(path=f'../docs/img/{n}.png')
            else: await g.screenshot(path=f'../docs/img/{n}.jpg',type='jpeg',quality=92)
        await b.close()
asyncio.run(m())
