'use strict';

const $ = selector => document.querySelector(selector);
const command = $('#command');
const notice = $('#notice');
let clearNotice;

document.querySelectorAll('[data-copy]').forEach(button => {
  button.addEventListener('click', async () => {
    try {
      await navigator.clipboard.writeText(command.textContent);
      button.classList.add('done');
      button.querySelector('use').setAttribute('href', '#check');
      notice.textContent = 'Homebrew command copied';
      setTimeout(() => {
        button.classList.remove('done');
        button.querySelector('use').setAttribute('href', '#copy');
      }, 1800);
    } catch {
      command.scrollIntoView({block: 'center'});
      const range = document.createRange();
      range.selectNodeContents(command);
      const selection = getSelection();
      selection.removeAllRanges();
      selection.addRange(range);
      notice.textContent = 'Copy the selected command manually.';
    }
    clearTimeout(clearNotice);
    clearNotice = setTimeout(() => { notice.textContent = ''; }, 2500);
  });
});

const zoom = $('dialog');
$('.screenshot').addEventListener('click', event => {
  if (!zoom.showModal || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
  event.preventDefault();
  zoom.showModal();
  $('.detail').scrollLeft = 0;
});
zoom.addEventListener('click', event => {
  if (event.target === zoom) zoom.close();
});

const demo = $('.playground');
const stage = $('.stage');
const modes = document.querySelectorAll('.modes button');
const handles = Object.fromEntries([...stage.querySelectorAll('[data-handle]')].map(button => [button.dataset.handle, button]));
const moon = $('#moon');
const origin = $('#origin');
const note = $('.note');
const input = note.querySelector('input');
const flip = $('#flip');
const instructions = {
  pin: 'Drag the pin or click anywhere. Select the note to edit it.',
  measure: 'Drag either end of the ruler to measure a distance.',
  move: 'Drag the moon. The stripes show its original position.'
};

let width, height, size, center, pin, move, ruler, drag;
const clamp = (n, low, high) => Math.min(high, Math.max(low, Math.round(n)));

function place(element, x, y) {
  element.style.left = x + 'px';
  element.style.top = y + 'px';
}

function renderPin() {
  const {x, y} = pin;
  place(handles.pin, x, y);
  // Keep the note on the image and leave the pin free to drag near each edge.
  const half = note.offsetWidth / 2;
  const dx = half + Math.min(width * .085, 94);
  const labelX = clamp(x + (x > width * .61 ? -dx : dx), half + 10, width - half - 10);
  const labelY = y + (y < 110 ? 75 : -75);
  place(note, labelX, labelY);
  document.querySelectorAll('.leader line').forEach(line => {
    line.setAttribute('x1', x);
    line.setAttribute('y1', y);
    line.setAttribute('x2', labelX);
    line.setAttribute('y2', labelY);
  });
  $('#position').textContent = 'X ' + x + '  ·  Y ' + y;
}

function renderMeasure() {
  const {vertical, start, end, cross} = ruler;
  const length = end - start;
  const middle = (start + end) / 2;
  const bar = $('.ruler');
  const label = $('#measure-layer output');
  $('#measure-layer').classList.toggle('vertical', vertical);
  bar.style.width = (vertical ? 3 : length) + 'px';
  bar.style.height = (vertical ? length : 3) + 'px';
  place(bar, vertical ? cross : middle, vertical ? middle : cross);
  place(handles.start, vertical ? cross : start, vertical ? start : cross);
  place(handles.end, vertical ? cross : end, vertical ? end : cross);
  label.textContent = length + ' px';
  if (vertical) {
    place(label, cross + (cross > width - 122 ? -74 : 74), middle);
  } else {
    place(label, clamp(middle, 54, width - 54), cross + (cross < 65 ? 48 : -48));
  }
  $('#position').textContent = vertical ? 'Vertical' : 'Horizontal';
}

function renderMove() {
  place(moon, move.x, move.y);
  place(handles.move, move.x, move.y);
  place(origin, center.x, center.y);
  const dx = move.x - center.x, dy = move.y - center.y;
  origin.hidden = !dx && !dy;
  const horizontal = dx ? Math.abs(dx) + ' px ' + (dx > 0 ? '→' : '←') : '';
  const vertical = dy ? Math.abs(dy) + ' px ' + (dy > 0 ? '↓' : '↑') : '';
  const label = $('#move-layer output');
  label.textContent = [horizontal, vertical].filter(Boolean).join('  ') || '0 px';
  const half = label.offsetWidth / 2 + 8;
  const below = move.y + size / 2 + 30;
  place(label, clamp(move.x, half, width - half), below > height - 23 ? move.y - size / 2 - 30 : below);
  $('#position').textContent = 'X ' + move.x + '  ·  Y ' + move.y;
}

function render() {
  if (demo.dataset.mode === 'move') {
    renderMove();
    return;
  }
  origin.hidden = true;
  place(moon, center.x, center.y);
  if (demo.dataset.mode === 'pin') renderPin();
  else renderMeasure();
}

function layout(reset) {
  const oldWidth = width;
  const oldHeight = height;
  width = stage.clientWidth;
  height = stage.clientHeight;
  size = moon.offsetWidth;
  center = {x: Math.round(width * .48), y: Math.round(height * .33)};
  if (reset) {
    pin = {x: center.x + Math.round(size * .36), y: center.y - Math.round(size * .24)};
    move = {x: center.x - Math.round(width * .16), y: center.y};
    ruler = {vertical: false, start: center.x - Math.floor(size / 2), end: center.x + Math.ceil(size / 2), cross: center.y};
    input.value = input.defaultValue;
  } else {
    // Keep edits when rotating a phone. Keep both ruler handles reachable.
    const scaleX = width / oldWidth;
    const scaleY = height / oldHeight;
    const scalePoint = (point, inset) => ({
      x: clamp(point.x * scaleX, inset, width - inset),
      y: clamp(point.y * scaleY, inset, height - inset)
    });
    pin = scalePoint(pin, 22);
    move = scalePoint(move, Math.ceil(size / 2) + 4);
    const along = ruler.vertical ? scaleY : scaleX;
    const limit = ruler.vertical ? height : width;
    ruler.start = clamp(ruler.start * along, 22, limit - 66);
    ruler.end = clamp(ruler.end * along, ruler.start + 44, limit - 22);
    ruler.cross = clamp(ruler.cross * (ruler.vertical ? scaleX : scaleY), 22, (ruler.vertical ? width : height) - 22);
  }
  render();
}

function selectTool(mode) {
  demo.dataset.mode = mode;
  for (const button of modes) {
    const name = button.dataset.mode;
    button.setAttribute('aria-pressed', name === mode);
    $('#' + name + '-layer').hidden = name !== mode;
  }
  $('#instruction').textContent = instructions[mode];
  flip.hidden = mode !== 'measure';
  render();
}

function flipRuler() {
  const vertical = !ruler.vertical;
  const limit = vertical ? height : width;
  const length = Math.min(ruler.end - ruler.start, limit - 44);
  // Use the same half on both axes so odd widths survive a round trip.
  const start = clamp(ruler.cross - Math.floor(length / 2), 22, limit - length - 22);
  ruler = {vertical, start, end: start + length, cross: Math.floor((ruler.start + ruler.end) / 2)};
  renderMeasure();
}

// Pointer and keyboard input share the same bounds and pixel calculations.
function moveHandle(handle, x, y) {
  if (handle === 'pin') {
    pin = {x: clamp(x, 22, width - 22), y: clamp(y, 22, height - 22)};
  } else if (handle === 'move') {
    const inset = Math.ceil(size / 2) + 4;
    move = {x: clamp(x, inset, width - inset), y: clamp(y, inset, height - inset)};
  } else {
    const at = ruler.vertical ? y : x;
    const max = ruler.vertical ? height : width;
    if (handle === 'start') ruler.start = clamp(at, 22, ruler.end - 44);
    else ruler.end = clamp(at, ruler.start + 44, max - 22);
    ruler.cross = ruler.vertical ? clamp(x, 22, width - 22) : clamp(y, 22, height - 22);
  }
  render();
}

stage.addEventListener('pointerdown', event => {
  if (!event.isPrimary || event.button !== 0 || event.target.closest('.note')) return;
  const button = event.target.closest('[data-handle]');
  if (!button) return;
  const rect = button.getBoundingClientRect();
  drag = {
    id: event.pointerId, handle: button.dataset.handle,
    x: event.clientX - rect.left - rect.width / 2,
    y: event.clientY - rect.top - rect.height / 2
  };
  button.setPointerCapture(event.pointerId);
  stage.classList.add('dragging');
});

stage.addEventListener('pointermove', event => {
  if (drag?.id !== event.pointerId) return;
  const rect = stage.getBoundingClientRect();
  moveHandle(drag.handle, event.clientX - rect.left - drag.x, event.clientY - rect.top - drag.y);
});

stage.addEventListener('lostpointercapture', event => {
  if (drag?.id !== event.pointerId) return;
  drag = null;
  stage.classList.remove('dragging');
});

stage.addEventListener('click', event => {
  if (event.target !== stage) return;
  const rect = stage.getBoundingClientRect();
  const x = event.clientX - rect.left, y = event.clientY - rect.top;
  let handle = demo.dataset.mode;
  if (handle === 'measure') handle = (ruler.vertical ? y : x) < (ruler.start + ruler.end) / 2 ? 'start' : 'end';
  moveHandle(handle, x, y);
});

const arrows = {ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1]};
demo.addEventListener('keydown', event => {
  if (event.target === input || event.altKey || event.ctrlKey || event.metaKey) return;
  if (event.key.toLowerCase() === 's' && demo.dataset.mode === 'measure') {
    event.preventDefault();
    if (!event.repeat) flipRuler();
    return;
  }
  const handle = event.target.dataset.handle;
  if (!handle || !Object.hasOwn(arrows, event.key)) return;
  event.preventDefault();
  const step = event.shiftKey ? 10 : 1;
  const [dx, dy] = arrows[event.key];
  moveHandle(handle, event.target.offsetLeft + dx * step, event.target.offsetTop + dy * step);
});

let savedNote;
input.addEventListener('focus', () => {
  savedNote = input.value;
  input.select();
});
input.addEventListener('keydown', event => {
  if (event.isComposing) return;
  if (event.key === 'Escape') input.value = savedNote;
  if (event.key === 'Enter' || event.key === 'Escape') input.blur();
});
for (const button of modes) button.addEventListener('click', () => selectTool(button.dataset.mode));
$('.reset').addEventListener('click', () => layout(true));
flip.addEventListener('click', flipRuler);
layout(true);
new ResizeObserver(() => {
  if (stage.clientWidth !== width || stage.clientHeight !== height || moon.offsetWidth !== size) layout(false);
}).observe(stage);
new ResizeObserver(() => {
  if (demo.dataset.mode === 'pin') renderPin();
}).observe(note);
