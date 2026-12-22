// The page of a street dealer: what they pay today, what you have and how much they still buy.
const root = document.getElementById('app')
const S = { labels: {}, data: null, busy: false, at: 0 }

const t = (key, ...args) => {
  let text = S.labels[key] ?? key
  for (const a of args) text = text.replace('%s', () => a)
  return text
}
const money = n => '$' + Number(n || 0).toLocaleString()

function h(tag, props, ...kids) {
  const el = document.createElement(tag)
  for (const [k, v] of Object.entries(props || {})) {
    if (v === undefined || v === null) continue
    if (k === 'class') el.className = v
    else if (k === 'text') el.textContent = v
    else if (k.startsWith('on')) el.addEventListener(k.slice(2), v)
    else if (k.includes('-')) el.setAttribute(k, v)
    else el[k] = v
  }
  for (const kid of kids) if (kid) el.append(kid)
  return el
}

function closeIcon() {
  const ns = 'http://www.w3.org/2000/svg'
  const svg = document.createElementNS(ns, 'svg')
  for (const [k, v] of Object.entries({ viewBox: '0 0 24 24', width: 18, height: 18, fill: 'none', stroke: 'currentColor', 'stroke-width': 1.8, 'stroke-linecap': 'round', 'aria-hidden': 'true' })) svg.setAttribute(k, v)
  const path = document.createElementNS(ns, 'path')
  path.setAttribute('d', 'M6 6l12 12M18 6L6 18')
  svg.append(path)
  return svg
}

async function post(name, body = {}) {
  try {
    const res = await fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', body: JSON.stringify(body) })
    return (await res.json()) || {}
  } catch {
    return { ok: false, err: 'err_generic' }
  }
}
const close = () => post('close')

function toast(text, ok) {
  root.querySelectorAll('.toast').forEach(e => e.remove())
  const node = h('div', { class: ok ? 'toast ok' : 'toast', text: (ok ? '✓ ' : '✕ ') + text, role: 'status' })
  root.querySelector('.win')?.append(node)
  setTimeout(() => node.remove(), 3200)
}

async function sell(p, amount) {
  if (S.busy) return
  S.busy = true
  const res = await post('sell', { name: p.name, amount, price: p.price })
  S.busy = false
  if (root.hidden) return
  const fresh = res.ok ? res : res.data?.ok && res.data
  if (fresh) { set(fresh); draw(p.name, amount > 1) }
  if (res.ok) toast(t('sold', res.sold, p.label, money(res.total)), true)
  else toast(t(res.err || 'err_generic'))
}

const fact = (label, value) => h('div', {}, h('span', { text: label }), h('b', { text: value }))

function row(p) {
  const max = Math.min(p.have, p.left)
  return h('section', { class: p.premium ? 'box premium' : 'box', 'data-name': p.name },
    h('div', { class: 'head' }, h('b', { text: p.label }), p.premium && h('span', { class: 'tag', text: '★ ' + t('premium') }), h('strong', { text: money(p.price) })),
    h('div', { class: 'facts' }, fact(t('you_have'), p.have), fact(t('still_buys'), `${p.left} / ${p.limit}`)),
    h('div', { class: 'line' },
      h('button', { class: 'one', text: t('sell_one'), disabled: max < 1, onclick: () => sell(p, 1) }),
      h('button', { class: 'all primary', text: max > 0 ? t('sell_all', max, money(max * p.price)) : t(p.left < 1 ? 'full' : 'nothing'), disabled: max < 1, onclick: () => sell(p, max) })))
}

function set(data) { S.data = data; S.at = Date.now() }
const clock = () => {
  const s = Math.max(0, S.data.left - (Date.now() - S.at) / 1000)
  return t('new_prices', Math.floor(s / 3600), Math.floor(s % 3600 / 60))
}

// focus: the product whose button gets the keyboard back after a sale.
function draw(focus, all) {
  root.replaceChildren(h('div', { class: focus ? 'win still' : 'win', role: 'dialog', 'aria-label': t('title') },
    h('header', {}, h('h1', { text: t('title') }), h('button', { class: 'x', title: t('close'), 'aria-label': t('close'), onclick: close }, closeIcon())),
    h('div', { class: 'body' }, ...S.data.products.map(row), h('div', { class: 'muted', text: clock() }))))
  if (focus) root.querySelector(`[data-name="${CSS.escape(focus)}"] .${all ? 'all' : 'one'}`)?.focus()
}

window.addEventListener('message', ({ data }) => {
  if (data.action === 'hide') { root.hidden = true; root.replaceChildren() }
  if (data.action === 'show') { S.labels = data.labels; S.busy = false; set(data.data); draw(); root.hidden = false }
})
window.addEventListener('keydown', e => { if (e.key === 'Escape' && !root.hidden) close() })
