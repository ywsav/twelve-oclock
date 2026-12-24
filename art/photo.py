import asyncio,os
from playwright.async_api import async_playwright
async def m():
    async with async_playwright() as p:
        b=await p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox'])
        for k,(w,h) in {'header':(1920,852),'banner':(1920,960),'social':(1280,640),'cover':(1280,720)}.items():
            g=await b.new_page(viewport={'width':w,'height':h}); await g.goto(f'file://{os.path.abspath("photo.html")}?k={k}'); await g.wait_for_timeout(700)
            await g.screenshot(path=f"../docs/img/{ {'social':'social-preview'}.get(k,k)}.jpg",type='jpeg',quality=92)
        await b.close()
asyncio.run(m())
