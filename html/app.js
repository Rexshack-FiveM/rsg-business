const root = document.getElementById('app')
const hud = document.getElementById('hud')
const S = { labels: {}, data: null, tab: 'overview', busy: false }
const huds = {}

const t = (key, ...args) => {
  let text = S.labels[key] ?? key
  for (const a of args) text = text.replace('%s', () => a)
  return text.replaceAll('%%', '%')
}
const num = n => Number(n || 0).toLocaleString()
const money = n => '$' + num(n)
// Empty Lua tables can arrive as objects, so lists are read through this.
const arr = v => Array.isArray(v) ? v : Object.values(v || {})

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
  for (const kid of kids.flat()) if (kid !== null && kid !== undefined && kid !== false) el.append(kid)
  return el
}

function closeIcon() {
  const ns = 'http://www.w3.org/2000/svg'
  const svg = document.createElementNS(ns, 'svg')
  for (const [k, v] of Object.entries({ viewBox: '0 0 24 24', width: 16, height: 16, fill: 'none', stroke: 'currentColor', 'stroke-width': 2, 'stroke-linecap': 'round', 'aria-hidden': 'true' })) svg.setAttribute(k, v)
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

function toast(text, ok) {
  const win = root.querySelector('.win')
  if (!win) return
  win.querySelectorAll('.toast').forEach(e => e.remove())
  const node = h('div', { class: ok ? 'toast ok' : 'toast', text: (ok ? '✓ ' : '✕ ') + text, role: 'status' })
  win.append(node)
  setTimeout(() => node.remove(), 2800)
}

// Sends an action. The answer is the whole new state, so the panel is redrawn from it.
async function act(name, data = {}) {
  if (S.busy) return
  S.busy = true
  const res = await post('rpc', { name, data })
  S.busy = false
  if (!res.ok) return toast(t(res.err || 'err_generic'))
  if (!S.data) return
  if (name === 'runCancel') return act('open')
  if (name === 'runStart') return close()
  S.data = res
  render()
  if (res.msg) toast(res.msg, true)
}

const close = () => post('close')
const button = (text, onclick, cls = '', disabled = false) => h('button', { class: cls, text, onclick, disabled })
const box = (title, ...kids) => h('section', { class: 'box' }, title && h('h3', { text: title }), ...kids)
const kv = (k, v) => h('div', { class: 'kv' }, h('span', { text: k }), h('span', { text: v }))
const hint = text => h('div', { class: 'muted', text })

function meter(value, max, label) {
  const p = max > 0 ? Math.max(0, Math.min(100, value / max * 100)) : 0
  const bar = h('i')
  bar.style.width = p + '%'
  return h('div', { class: p < 20 ? 'meter low' : 'meter', role: 'progressbar', 'aria-label': label, 'aria-valuenow': Math.round(p) }, bar)
}

// A text box. While it has the cursor the game gets no keys.
function field(label, value) {
  const node = h('input', { type: 'text', placeholder: label, maxLength: 9, value: value ?? '', autocomplete: 'off', inputMode: 'numeric', 'aria-label': label })
  node.addEventListener('input', () => { node.value = node.value.replace(/\D/g, '') })
  node.addEventListener('focus', () => post('typing', { on: true }))
  node.addEventListener('blur', () => post('typing', { on: false }))
  return node
}

function confirm(text, yes) {
  const bg = h('div', { class: 'modalbg' }, h('div', { class: 'modal', role: 'dialog' }, h('div', { text }),
    h('div', { class: 'line' }, button(t('cancel'), () => bg.remove()), button(t('confirm'), () => { bg.remove(); yes() }, 'primary'))))
  root.querySelector('.win').append(bg)
}

const views = {
  overview() {
    const d = S.data
    const supplies = box(t('supplies'),
      h('div', { class: 'big', text: `${num(d.stock)} / ${num(d.capacity)}` }), meter(d.stock, d.capacity, t('stock')),
      hint(t('trade_hint', d.minutes, money(d.income))),
      d.run
        ? [hint(t('run_active', d.run.name)), d.run.mine && button(t('run_cancel'), () => act('runCancel'), 'solid')]
        : button(t('run_start'), () => act('runStart'), 'primary', d.stock >= d.capacity),
      d.ordered ? hint(t('order_coming', d.ordered.units, d.ordered.minutes))
        : d.order && button(t('order_button', d.order.units, money(d.order.price)), () => confirm(t('order_ask', d.order.units, money(d.order.price), d.order.minutes), () => act('order'))))
    const b = d.band
    const manages = d.role !== 'worker'
    const band = b && box(t(b.kind), hint(b.left ? t(b.kind + '_playing', b.left) : t(b.kind + '_hint', b.minutes, b.gain, b.tips)),
      !b.left && manages && (b.wait ? hint(t(b.kind + '_wait', b.wait))
        : button(t(b.kind + '_book', money(b.price)), () => confirm(t(b.kind + '_ask', money(b.price), b.minutes), () => act('band')))))
    const amount = field(t('amount'))
    const right = h('div', { class: 'box' }, h('h3', { text: t('popularity') }), h('div', { class: 'big', text: d.popularity + '%' }),
      meter(d.popularity, 100, t('popularity')), hint(t('popularity_hint')), d.role !== 'owner' && d.wage > 0 && kv(t('run_pay'), money(d.wage)))
    const safe = d.safe !== undefined && box(t('safe'),
      h('div', { class: 'big', text: money(d.safe) }), meter(d.safe, d.safeSize, t('safe')), hint(t('safe_hint', money(d.safeSize))),
      d.role === 'owner' && [h('div', { class: 'line' }, amount, button(t('all'), () => { amount.value = d.safe })),
        button(t('withdraw'), () => act('withdraw', { amount: amount.value }), 'primary', d.safe < 1)])
    return [d.trouble && h('div', { class: 'notice', text: '! ' + t(d.trouble === 'robbery' ? 'hud_go_robbery' : 'hud_go_attack') }),
      h('div', { class: 'cols' }, h('div', { class: 'body', style: 'padding:0' }, supplies, band), h('div', { class: 'body', style: 'padding:0' }, safe, right))]
  },
  upgrades() {
    return [h('div', { class: 'cols' }, arr(S.data.upgrades).map(u => box(t('up_' + u.id),
      hint(t('up_' + u.id + '_desc', u.add)), kv(t('level'), `${u.level} / ${u.max}`),
      u.price ? button(t('buy_for', money(u.price)), () => confirm(t('upgrade_ask', t('up_' + u.id), money(u.price)), () => act('upgrade', { kind: u.id })), 'primary') : hint('✓ ' + t('err_maxed'))))) ]
  },
  staff() {
    const d = S.data, staff = arr(d.staff)
    const id = field(t('player_id')), wage = field(t('run_pay'), d.wage)
    const role = h('select', { 'aria-label': t('role') }, ['worker', 'manager'].map(r => h('option', { value: r, text: t('role_' + r) })))
    return [h('div', { class: 'cols' },
      box(`${t('tab_staff')} (${staff.length} / ${d.places})`, staff.length ? staff.map(s => h('div', { class: 'row' },
        h('div', { class: 'grow' }, h('div', { text: s.name }), h('div', { class: 'sub', text: t('role_' + s.role) })),
        button(t('fire'), () => confirm(t('fire_ask', s.name), () => act('fire', { citizenid: s.citizenid })), 'small'))) : hint(t('no_staff'))),
      h('div', { class: 'body', style: 'padding:0' },
        box(t('hire'), h('div', { class: 'line' }, id, role), hint(t('hire_hint')), button(t('hire'), () => act('hire', { player: id.value, role: role.value }), 'primary')),
        box(t('run_pay'), wage, hint(t('wage_hint', money(d.maxWage))), button(t('save'), () => act('wage', { amount: wage.value })))))]
  },
  history() {
    const rows = arr(S.data.log)
    const units = { run: '+', arrived: '+', attack_lost: '−' }
    const cash = { withdraw: '−', order: '−', band: '−', show: '−', robbery_lost: '−', bought: '−', upgrade: '−' }
    return rows.length ? rows.map(r => h('div', { class: 'row' },
      h('div', { class: 'grow' }, h('div', { text: t('log_' + r.kind) }),
        h('div', { class: 'sub', text: [new Date(r.created * 1000).toLocaleString([], { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' }), r.name].filter(Boolean).join(' · ') })),
      r.amount > 0 && h('b', { text: units[r.kind] ? `${units[r.kind]}${num(r.amount)} ${t('stock')}` : (cash[r.kind] || '') + money(r.amount) }))) : [hint(t('no_history'))]
  },
}

function content() {
  const d = S.data
  if (d.forSale) {
    const f = d.forSale
    return [h('div', { class: 'big', text: money(f.price) }), hint(t(f.club ? 'sale_text_club' : 'sale_text', f.minutes, money(f.unit))), hint(t('sale_text2')),
      kv(t('start_stock'), num(f.stock)), kv(t('sell_back'), f.back + '%'),
      button(t('buy'), () => confirm(t('buy_ask', d.label, money(f.price)), () => act('buy')), 'primary')]
  }
  if (!d.role) return [kv(t('role_owner'), d.owner), hint(t('not_yours'))]
  return views[S.tab]()
}

function render() {
  const d = S.data
  const tabs = d.role === 'owner' ? ['overview', 'upgrades', 'staff', 'history'] : d.role ? ['overview', 'history'] : []
  if (!tabs.includes(S.tab)) S.tab = 'overview'
  root.replaceChildren(h('div', { class: d.role ? 'win' : 'win narrow' },
    h('header', {}, h('h1', { text: d.label }), d.role && h('span', { class: 'muted', text: t('role_' + d.role) }),
      d.sell !== undefined && button(t('sell'), () => confirm(t('sell_ask', d.label, money(d.sell)), () => act('sell')), 'small'),
      h('button', { class: 'x', onclick: close, title: t('close'), 'aria-label': t('close') }, closeIcon())),
    tabs.length > 0 && h('nav', {}, tabs.map(id => button(t('tab_' + id), () => { S.tab = id; render() }, id === S.tab ? 'on' : ''))),
    h('div', { class: 'body' }, content())))
}

function drawHud() {
  hud.replaceChildren(...Object.entries(huds).map(([id, d]) => h('div', { class: 'card ' + id }, h('b', { text: d.title }), h('div', { text: d.text }),
    d.percent !== undefined && [h('div', { class: 'muted', text: `${d.label}: ${d.percent}%` }), meter(d.percent, 100, d.label)])))
}

window.addEventListener('message', ({ data }) => {
  if (data.action === 'show') {
    S.labels = data.labels || {}
    S.data = data.data
    S.tab = 'overview'
    S.busy = false
    render()
    root.hidden = false
  } else if (data.action === 'hide') {
    S.data = null
    root.hidden = true
    root.replaceChildren()
  } else if (data.action === 'hud') {
    if (data.data) huds[data.id] = data.data
    else delete huds[data.id]
    drawHud()
  }
})
window.addEventListener('keydown', e => {
  if (e.key !== 'Escape' || !S.data) return
  const modal = root.querySelector('.modalbg')
  if (modal) modal.remove()
  else close()
})
