const {chromium}=require("playwright-core")
const {execFileSync}=require("node:child_process")
const fs=require("node:fs")

async function test(){
  const browser=await chromium.launch({channel:"chrome",headless:true})
  try {
    const page=await browser.newPage({ignoreHTTPSErrors:true})
    page.setDefaultTimeout(15000)
    const host="https://localhost:8090"
    await page.goto(host+"/auth/login?return_url="+encodeURIComponent(host+"/applications"))
    try {
      await page.locator('input[type=password]').waitFor()
      if(new URL(page.url()).origin!==host) throw Error("Unexpected sign-in host")
      const password=execFileSync("swift",["scripts/vault.swift","decrypt"],{
        input:fs.readFileSync("../.lab-backup/student.enc")}).toString().trim()
      await page.locator('input[name=login]').fill("student@lab.invalid")
      await page.locator('input[type=password]').fill(password)
      await page.locator('input[type=password]').press("Enter")
      await page.getByText("shortener-dev",{exact:true}).first().waitFor()
      const visible=await page.evaluate(async()=> (await (await fetch("/api/v1/applications")).json()).items.map(x=>x.metadata.name))
      console.log(visible)
      if(visible.join()!=="shortener-dev")throw Error("Unexpected grants")
    }catch(error){
      console.log(new URL(page.url()).pathname,(await page.locator('body').innerText()).slice(0,180))
      throw error
    }
  }finally{await browser.close()}
}
test()
