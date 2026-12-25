// The panel next to the car. It never takes the mouse, so push-to-talk keeps working.
const side = document.getElementById('panel')

function h(tag, props, ...kids) {
  const el = document.createElement(tag)
  if (props.class) el.className = props.class
  if (props.text !== undefined) el.textContent = props.text
  el.append(...kids)
  return el
}

window.addEventListener('message', ({ data }) => {
  if (data.action === 'hide') side.hidden = true
  if (data.action !== 'panel') return
  side.className = ['right', 'left', 'top-left', 'top'].includes(data.position) ? data.position : 'right'
  // An empty Lua table arrives as an object
  const rows = Array.isArray(data.rows) ? data.rows : []
  side.replaceChildren(h('h2', { text: data.title }), h('div', { class: 'status', text: data.status }),
    ...rows.map(([label, value]) => h('div', { class: 'mrow' }, h('span', { text: label }), h('b', { text: value }))))
  side.hidden = false
})
