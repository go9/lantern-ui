// MIX_ENV=test PORT=4013 mix run --no-halt test/qa/server.exs
// BASE=http://127.0.0.1:4013 CHROME_PATH=/path/to/chrome node test/qa/money_input.mjs
//
// Real-browser check of `<.input type="money">`: real key presses (so the
// browser's own beforeinput/Backspace/Delete run, which jsdom cannot prove),
// caret positions, and what LiveView receives.
import assert from 'node:assert/strict'
import fs from 'node:fs/promises'
import puppeteer from 'puppeteer-core'

const browser = await puppeteer.launch({
  executablePath: process.env.CHROME_PATH || '/usr/bin/chromium',
  headless: true,
  args: process.env.CHROME_NO_SANDBOX ? ['--no-sandbox'] : [],
})
const page = await browser.newPage()
const base = process.env.BASE || 'http://127.0.0.1:4013'
const shots = process.env.QA_SHOTS || 'test/qa/screenshots/money_input'
const errors = []
page.on('pageerror', error => errors.push(error.message))
await fs.mkdir(shots, {recursive: true})

const A = '#deal_amount'
const P = '#deal_price'
const state = sel => page.$eval(sel, el => [el.value, el.selectionStart])
const caret = (sel, at) => page.$eval(sel, (el, at) => el.setSelectionRange(at, at), at)
const selectAll = sel => page.$eval(sel, el => el.select())
const params = needle =>
  page.waitForFunction(n => document.querySelector('#money-params').textContent.includes(n), {timeout: 3000}, needle)
const paste = (sel, text) =>
  page.$eval(sel, (el, text) => {
    const data = new DataTransfer()
    data.setData('text/plain', text)
    el.dispatchEvent(new ClipboardEvent('paste', {clipboardData: data, bubbles: true, cancelable: true}))
  }, text)

try {
  await page.emulateMediaFeatures([{name: 'prefers-color-scheme', value: 'light'}])
  await page.setViewport({width: 640, height: 440})
  await page.goto(`${base}/money`)
  await page.waitForSelector('.phx-connected')
  assert.deepEqual(await state(A), ['4,000', 0], 'server renders the amount grouped')

  await page.click(A)
  await selectAll(A)
  await page.keyboard.press('Backspace')
  await page.keyboard.type('400000')
  assert.deepEqual(await state(A), ['400,000', 7])
  await params('"amount" => "400,000"')
  await page.screenshot({path: `${shots}/typed.jpg`})

  await caret(A, 1) // 4|00,000
  await page.keyboard.type('5')
  assert.deepEqual(await state(A), ['4,500,000', 3], 'caret stays after the typed digit')

  await caret(A, 6) // 4,500,|000
  await page.keyboard.press('Backspace')
  assert.deepEqual(await state(A), ['450,000', 3], 'backspace over a separator deletes the digit before it')

  await caret(A, 3) // 450|,000
  await page.keyboard.press('Delete')
  assert.deepEqual(await state(A), ['45,000', 4], 'delete over a separator deletes the digit after it')

  await selectAll(A)
  await page.keyboard.type('7')
  assert.deepEqual(await state(A), ['7', 1], 'select-all and type replaces')

  await selectAll(A)
  await paste(A, '$4,000,000.00')
  assert.deepEqual(await state(A), ['4,000,000', 9], 'paste drops currency, separators and cents')
  await params('"amount" => "4,000,000"')

  await page.keyboard.type('x.')
  assert.deepEqual(await state(A), ['4,000,000', 9], 'letters and a decimal point are dropped')

  await page.click(P)
  await selectAll(P)
  await page.keyboard.type('1234567.891')
  assert.deepEqual(await state(P), ['1,234,567.89', 12], 'decimals={2}')
  await params('"price" => "1234567.89"') // submit="raw"

  await page.click(A)
  await selectAll(A)
  await page.keyboard.press('Backspace')
  await page.waitForSelector('#deal_amount-error')
  assert.deepEqual(await state(A), ['', 0], 'the focused input survives the error re-render')
  await page.screenshot({path: `${shots}/error.jpg`})

  assert.deepEqual(await page.$eval('#deal_fixed', el => [el.disabled, el.value]), [true, '250,000'])
  assert.deepEqual(errors, [])
  console.log('money input: ok')
} finally {
  await browser.close()
}
