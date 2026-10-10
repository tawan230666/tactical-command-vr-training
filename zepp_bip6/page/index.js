import { requestPermission } from '@zos/app'
import { start } from '@zos/app-service'
import {
  resetPageBrightTime,
  setPageBrightTime,
  setScreenOff,
} from '@zos/display'
import { localStorage } from '@zos/storage'
import { align, createWidget, prop, text_style, widget } from '@zos/ui'

const SERVICE_FILE = 'app-service/tracker'
const MODE_KEY = 'screen_mode'
const MODE_ALWAYS_ON = 'always_on'
const MODE_BACKGROUND = 'background'
const MAX_BRIGHT_TIME_MS = 2147483000

Page({
  state: {
    mode: MODE_BACKGROUND,
    statusWidget: null,
    alwaysOnButton: null,
    backgroundButton: null,
  },

  onInit() {
    this.state.mode = localStorage.getItem(MODE_KEY, MODE_BACKGROUND)
  },

  build() {
    createWidget(widget.FILL_RECT, {
      x: 0,
      y: 0,
      w: 390,
      h: 450,
      color: 0x07111d,
    })
    createWidget(widget.TEXT, {
      x: 24,
      y: 28,
      w: 342,
      h: 44,
      text: 'TACTICAL TRACKER',
      color: 0x5ad7ff,
      text_size: 27,
      align_h: align.CENTER_H,
      align_v: align.CENTER_V,
      text_style: text_style.NONE,
    })
    createWidget(widget.TEXT, {
      x: 28,
      y: 78,
      w: 334,
      h: 52,
      text: 'เลือกการทำงานของหน้าจอ',
      color: 0xffffff,
      text_size: 21,
      align_h: align.CENTER_H,
      align_v: align.CENTER_V,
    })

    this.state.alwaysOnButton = createWidget(widget.BUTTON, {
      x: 30,
      y: 145,
      w: 330,
      h: 72,
      radius: 18,
      normal_color: 0x173047,
      press_color: 0x24516f,
      color: 0xffffff,
      text_size: 22,
      text: 'เปิดหน้าจอตลอด',
      click_func: () => this.setMode(MODE_ALWAYS_ON),
    })
    this.state.backgroundButton = createWidget(widget.BUTTON, {
      x: 30,
      y: 232,
      w: 330,
      h: 72,
      radius: 18,
      normal_color: 0x173047,
      press_color: 0x24516f,
      color: 0xffffff,
      text_size: 21,
      text: 'ปิดจอได้ • ทำงานต่อ',
      click_func: () => this.setMode(MODE_BACKGROUND),
    })
    this.state.statusWidget = createWidget(widget.TEXT, {
      x: 24,
      y: 318,
      w: 342,
      h: 48,
      color: 0x45d6a5,
      text_size: 19,
      align_h: align.CENTER_H,
      align_v: align.CENTER_V,
      text_style: text_style.NONE,
      text: '',
    })
    createWidget(widget.BUTTON, {
      x: 90,
      y: 378,
      w: 210,
      h: 52,
      radius: 16,
      normal_color: 0x26384a,
      press_color: 0x3a5268,
      color: 0xffffff,
      text_size: 19,
      text: 'ปิดหน้าจอตอนนี้',
      click_func: () => {
        this.setMode(MODE_BACKGROUND)
        setScreenOff()
      },
    })

    this.startBackgroundTracking()
    this.applyMode()
  },

  startBackgroundTracking() {
    const startService = () => {
      start({
        file: SERVICE_FILE,
        param: 'source=watch',
        reload: true,
        complete_func: ({ result }) => {
          localStorage.setItem('service_running', result === true)
          this.renderStatus()
        },
      })
    }
    const permissionResult = requestPermission({
      permissions: ['device:os.bg_service'],
      callback: (result) => {
        if (result && result[0] === 0) startService()
        else this.renderStatus('กรุณาอนุญาตการทำงานเบื้องหลัง')
      },
    })
    if (permissionResult === 2) startService()
  },

  setMode(mode) {
    this.state.mode = mode
    localStorage.setItem(MODE_KEY, mode)
    this.applyMode()
  },

  applyMode() {
    if (this.state.mode === MODE_ALWAYS_ON) {
      setPageBrightTime({ brightTime: MAX_BRIGHT_TIME_MS })
    } else {
      resetPageBrightTime()
    }
    this.renderStatus()
    this.renderButtons()
  },

  renderStatus(message) {
    if (!this.state.statusWidget) return
    const modeLabel = this.state.mode === MODE_ALWAYS_ON
      ? 'หน้าจอเปิดตลอด • กำลังติดตาม'
      : 'ปิดจอได้ • ยังคงติดตาม'
    this.state.statusWidget.setProperty(prop.TEXT, message || modeLabel)
  },

  renderButtons() {
    if (!this.state.alwaysOnButton || !this.state.backgroundButton) return
    this.state.alwaysOnButton.setProperty(prop.MORE, {
      x: 30, y: 145, w: 330, h: 72,
      text: this.state.mode === MODE_ALWAYS_ON
        ? '✓ เปิดหน้าจอตลอด'
        : 'เปิดหน้าจอตลอด',
    })
    this.state.backgroundButton.setProperty(prop.MORE, {
      x: 30, y: 232, w: 330, h: 72,
      text: this.state.mode === MODE_BACKGROUND
        ? '✓ ปิดจอได้ • ทำงานต่อ'
        : 'ปิดจอได้ • ทำงานต่อ',
    })
  },

  onDestroy() {
    resetPageBrightTime()
  },
})
