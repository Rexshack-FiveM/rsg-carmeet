// The page of the car meet, the panel on the screen and the countdown. The server decides everything.
const root = document.getElementById('app')
const hud = document.getElementById('hud')
const count = document.getElementById('count')
const S = { labels: {}, config: {}, data: null, tab: 'meet', kind: 'h2h', legs: 3, stake: 0, board: 'lap', boards: null, busy: false }
const TABS = ['meet', 'track', 'boards']
const BOARDS = ['lap', 'h2h', 'dash', 'wins', 'points']
let poll = null, clockTimer = null, countTimer = null, pressed = false

const t = (key, ...args) => {
  let text = S.labels[key] ?? key
  for (const a of args) text = text.replace('%s', () => a)
  return text
}
const arr = x => (Array.isArray(x) ? x : [])
const money = n => '$' + Number(n || 0).toLocaleString('en-US')
const time = (ms, digits = 3) => {
  const f = 10 ** digits, all = Math.floor(ms * f / 1000)
  return `${Math.floor(all / 60 / f)}:${((all % (60 * f)) / f).toFixed(digits).padStart(3 + digits, '0')}`
}
const clock = s => `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, '0')}`

function h(tag, props, ...kids) {
  const el = document.createElement(tag)
  for (const [k, v] of Object.entries(props || {})) {
    if (v === undefined || v === null) continue
    if (k === 'class') el.className = v
    else if (k === 'text') el.textContent = v
    else if (k.startsWith('on')) el.addEventListener(k.slice(2), v)
    else if (k.includes('-') || k === 'role') el.setAttribute(k, v)
    else el[k] = v
  }
  for (const kid of kids.flat()) if (kid) el.append(kid)
  return el
}
function svg(tag, attrs, ...kids) {
  const el = document.createElementNS('http://www.w3.org/2000/svg', tag)
  for (const [k, v] of Object.entries(attrs)) el.setAttribute(k, v)
  el.append(...kids)
  return el
}
const icon = d => svg('svg', { viewBox: '0 0 24 24', 'aria-hidden': 'true', class: 'icon' }, svg('path', { d }))
const CLOSE = 'M6 6l12 12M18 6L6 18'
const CAR = 'M3 16v-4l2.5-5.5h13L21 12v4M3 16h18M3 12h18M6 16v2.5M18 16v2.5'

async function post(name, body = {}) {
  try {
    const res = await fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', body: JSON.stringify(body) })
    return (await res.json()) || {}
  } catch {
    return { ok: false, err: 'err_generic' }
  }
}
const close = () => post('close')

function toast(text, good) {
  root.querySelectorAll('.toast').forEach(e => e.remove())
  const el = h('div', { class: 'toast' + (good ? ' good' : ''), text, role: good ? 'status' : 'alert' })
  root.append(el)
  setTimeout(() => el.remove(), 3500)
}
async function refresh() {
  const res = await post('page')
  if (root.hidden || !res.ok) return
  S.data = res
  draw()
}
async function ask(name, body, good) {
  if (S.busy) return
  S.busy = true
  const res = await post(name, body)
  S.busy = false
  if (root.hidden) return
  if (res.ok) { if (good) toast(t(good), true) } else toast(t(res.err || 'err_generic', res.arg ?? ''))
  refresh()
}
async function loadBoards() {
  const res = await post('boards')
  if (root.hidden) return
  S.boards = res.ok ? res : { failed: true }
  draw()
}

/* ------------------------------------------------------------ parts */
const fact = (label, value) => h('div', { class: 'fact' }, h('span', { text: label }), h('b', { text: value }))
const btn = (text, onclick, cls = '', disabled = false) => h('button', { class: 'btn ' + cls, text, onclick, disabled })
const card = (title, chip, ...kids) => h('section', { class: 'card' }, h('div', { class: 'top' }, h('b', { text: title }), chip ? h('span', { class: 'chip', text: chip }) : null), ...kids)
const help = text => h('p', { class: 'help', text })
function choice(label, values, value, show, set) {
  return h('div', { class: 'field' }, h('span', { text: label }), h('div', { class: 'seg', role: 'group', 'aria-label': label },
    values.map(v => h('button', { text: show(v), 'aria-pressed': String(v === value), onclick: () => set(v) }))))
}

/* ------------------------------------------------------------ the meet */
function perks(l) {
  return [t('perk_cars', l.cars), l.discount ? t('perk_discount', l.discount + '%') : null].filter(Boolean).join(', ')
}
function membership(d) {
  const levels = arr(S.config.levels)
  if (!d.me) {
    return card(t('membership'), null, help(t('member_why')),
      h('div', { class: 'acts' }, btn(d.price ? t('join_for', money(d.price)) : t('join_free'), () => ask('join', { price: d.price }, 'did_join'), 'go')))
  }
  const now = levels[d.me.level - 1], next = levels[d.me.level]
  const part = next ? (d.me.points - now.at) / (next.at - now.at) : 1
  return card(t('reputation'), t('level_n', d.me.level),
    h('div', { class: 'bar', role: 'img', 'aria-label': t('points_n', d.me.points) }, h('i', { style: `width:${Math.round(Math.max(0, Math.min(1, part)) * 100)}%` })),
    h('div', { class: 'facts' }, fact(t('points'), next ? `${d.me.points} / ${next.at}` : String(d.me.points)), fact(t('today'), `${d.today} / ${S.config.daily}`)),
    h('ol', { class: 'levels' }, levels.map((l, i) => h('li', { class: i + 1 <= d.me.level ? 'have' : '' }, h('span', { text: `${i + 1 <= d.me.level ? '✓ ' : ''}${t('level_n', i + 1)}` }), h('small', { text: perks(l) }), h('b', { text: String(l.at) })))))
}
function vote(d) {
  const show = d.show || {}, cars = arr(show.cars), p = S.config.points || {}
  return card(t('vote_title'), t('ends_in', clock(show.left || 0)),
    show.last ? help(t('last_winner', show.last.name, show.last.label)) : null,
    !cars.length ? help(t('no_cars')) : h('ol', { class: 'board' }, cars.map((c, i) => h('li', { class: c.mine ? 'me' : '' },
      h('span', { class: 'n', text: String(i + 1) }), h('span', { class: 'who' }, c.label, h('small', { text: c.name + (c.mine ? ` (${t('you')})` : '') })),
      h('b', { text: t('votes_n', c.votes) }),
      c.mine ? btn(t('unshow'), () => ask('unshow', {}, 'did_unshow')) : c.own ? null
        : show.voted === c.place ? h('span', { class: 'chip', text: '✓ ' + t('voted') }) : btn(t('vote'), () => ask('vote', { place: c.place }, 'did_vote'), 'go', !d.me || d.zone !== 'hall')))),
    help(t('vote_help', S.config.minCars, S.config.minVotes)), help(t('show_help', p.show, p.show + p.best)))
}

/* ------------------------------------------------------------ the track */
function openRace(o, d) {
  const money0 = o.stake > 0
  return h('section', { class: 'card open' },
    h('div', { class: 'top' }, h('b', { text: t('kind_' + o.kind) }), h('span', { class: 'chip', text: t('starts_n', clock(o.left)) })),
    h('div', { class: 'facts' }, fact(t('host'), o.host), fact(t('racers'), `${o.count} / ${o.max}`), money0 ? fact(t('stake'), money(o.stake)) : null, o.kind === 'h2h' ? fact(t('legs'), String(o.legs)) : null),
    o.inside ? help(t('be_there')) : null,
    h('div', { class: 'acts' },
      !o.inside ? btn(money0 ? t('enter_for', money(o.stake)) : t('enter'), () => ask('enter', { id: o.id }, 'did_enter'), 'go', !d.me || d.track.busy || o.count >= o.max) : null,
      o.mine ? btn(t('begin'), () => ask('begin'), 'go', o.count < 2) : null,
      o.inside ? btn(t('leave'), () => ask('quit')) : null))
}
function setUp(d) {
  const kinds = ['h2h', 'dash'].filter(k => !arr(d.track.lobbies).some(o => o.kind === k))
  if (!kinds.length || d.track.busy) return null
  const kind = kinds.includes(S.kind) ? S.kind : kinds[0], max = S.config.maxStake
  const stake = h('input', { type: 'number', id: 'stake', min: 0, max, step: 50, value: S.stake, oninput: e => { S.stake = Math.max(0, Math.min(max, Math.floor(Number(e.target.value) || 0))) } })
  return card(t('set_up'), null,
    choice(t('kind'), kinds, kind, k => t('kind_' + k), k => { S.kind = k; draw() }),
    help(kind === 'h2h' ? t('help_h2h') : t('help_dash', S.config.targets)),
    kind === 'h2h' ? choice(t('legs'), arr(S.config.legs), S.legs, String, v => { S.legs = v; draw() }) : null,
    kind === 'h2h' && max > 0 ? h('label', { class: 'field' }, h('span', { text: `${t('stake')} (${t('up_to', money(max))})` }), stake) : null,
    h('div', { class: 'acts' }, btn(t('host_race'), () => ask('host', { kind, stake: kind === 'h2h' ? S.stake : 0, legs: S.legs }, 'did_host'), 'go', !d.me)))
}
function testCars(d) {
  const may = d.me ? arr(S.config.levels)[d.me.level - 1].cars : 0
  return card(t('test_cars'), null, help(t('test_help')),
    h('ul', { class: 'board' }, arr(S.config.cars).map((name, i) => {
      const from = arr(S.config.levels).findIndex(l => l.cars > i) + 1
      return h('li', {}, h('span', { class: 'who', text: name }), i < may ? btn(t('drive'), () => ask('testcar', { car: i + 1 }), 'go', d.zone !== 'track' || d.track.busy) : h('small', { text: t('from_level', from) }))
    })))
}
function track(d) {
  return [
    !d.me ? h('p', { class: 'note', text: t('members_only') }) : d.zone !== 'track' ? h('p', { class: 'note', text: t('go_track') }) : null,
    ...arr(d.track.lobbies).map(o => openRace(o, d)),
    setUp(d),
    card(t('kind_trial'), d.me && d.me.best ? t('best_n', time(d.me.best)) : null, help(t('help_trial'))),
    testCars(d)]
}

/* ------------------------------------------------------------ leaderboards */
function boards() {
  const b = S.boards
  const tabs = h('div', { class: 'seg wrap', role: 'group', 'aria-label': t('tab_boards') }, BOARDS.map(k => h('button', { text: t('board_' + k), 'aria-pressed': String(S.board === k), onclick: () => { S.board = k; draw() } })))
  if (!b) return [tabs, help('…')]
  if (b.failed) return [tabs, help(t('err_generic'))]
  const list = arr(b.boards[S.board]), winners = arr(b.winners)
  return [tabs,
    card(t('board_' + S.board), null, !list.length ? help(t('board_empty')) : h('ol', { class: 'board' }, list.map((x, i) =>
      h('li', { class: x.me ? 'me' : '' }, h('span', { class: 'n', text: String(i + 1) }), h('span', { class: 'who' }, x.name + (x.me ? ` (${t('you')})` : ''), x.vehicle ? h('small', { text: x.vehicle }) : null), h('b', { text: S.board === 'lap' ? time(x.value) : String(x.value) }))))),
    card(t('winners'), null, !winners.length ? help(t('winners_empty')) : h('ul', { class: 'board' }, winners.map(x =>
      h('li', {}, h('span', { class: 'who' }, x.vehicle, h('small', { text: x.name })), h('small', { text: new Date(x.created * 1000).toLocaleDateString() }), h('b', { text: t('votes_n', x.votes) })))))]
}

function draw() {
  const d = S.data
  if (!d) return
  const active = [...root.querySelectorAll('button, input')].indexOf(document.activeElement), said = document.activeElement?.textContent
  const kept = root.querySelector('.body')?.scrollTop || 0
  const toasts = [...root.querySelectorAll('.toast')] // a message stays when the page is drawn again
  root.replaceChildren(
    h('header', { class: 'head' }, h('span', { class: 'logo' }, icon(CAR)), h('h1', { text: t('title') }), h('button', { class: 'x', title: t('close'), 'aria-label': t('close'), onclick: close }, icon(CLOSE))),
    h('nav', { class: 'tabs', role: 'tablist' }, TABS.map(k => h('button', { class: 'btn', role: 'tab', text: t('tab_' + k), 'aria-selected': String(S.tab === k), onclick: () => {
      S.tab = k
      draw()
      root.querySelector('.body').scrollTop = 0
      if (k === 'boards') loadBoards()
    } }))),
    h('div', { class: 'body' }, S.tab === 'meet' ? [vote(d), membership(d)] : S.tab === 'track' ? track(d) : boards()), ...toasts)
  root.querySelector('.body').scrollTop = kept
  const again = active >= 0 && root.querySelectorAll('button, input')[active] // the keyboard stays where it was
  if (again && again.textContent === said) again.focus({ preventScroll: true })
}

/* ------------------------------------------------------------ the panel */
function panel(d) {
  clearInterval(clockTimer)
  hud.className = ['right', 'left', 'top-left'].includes(d.position) ? d.position : 'right'
  hud.hidden = !d.title || d.hidden === true
  if (hud.hidden) return hud.replaceChildren()
  const timer = d.since !== undefined ? h('div', { class: 'timer', text: time(d.since, 1) }) : null
  if (timer) {
    const from = performance.now() - d.since
    clockTimer = setInterval(() => { timer.textContent = time(performance.now() - from, 1) }, 100)
  }
  hud.replaceChildren(h('h3', { text: d.title }), h('div', { class: 'status', text: d.status || '' }), ...[timer].filter(Boolean),
    ...arr(d.rows).map(([a, b, kind, me]) => { const el = fact(a, kind === 'time' ? time(b) : b); if (me) el.classList.add('me'); return el }))
}
function counter(d) {
  clearTimeout(countTimer)
  count.hidden = !d.text
  count.textContent = d.text || ''
  if (d.last) countTimer = setTimeout(() => { count.hidden = true }, 1200)
}

window.addEventListener('message', ({ data }) => {
  if (data.action === 'hud') panel(data)
  if (data.action === 'count') counter(data)
  if (data.action === 'close') { root.hidden = true; root.replaceChildren(); clearInterval(poll) }
  if (data.action === 'open') {
    Object.assign(S, { labels: data.labels, config: data.config, data: data.data, boards: null, busy: false, tab: data.tab })
    if (!arr(S.config.legs).includes(S.legs)) S.legs = arr(S.config.legs)[0]
    root.hidden = false
    draw()
    clearInterval(poll)
    // Not while somebody types a stake or presses a button: drawing again would take it away.
    poll = setInterval(() => { if (document.activeElement?.id !== 'stake' && !S.busy && !pressed) refresh() }, 3000)
  }
})
window.addEventListener('pointerdown', () => { pressed = true })
for (const ev of ['pointerup', 'pointercancel', 'blur']) window.addEventListener(ev, () => { pressed = false })
window.addEventListener('keydown', e => { if (e.key === 'Escape' && !root.hidden) close() })
