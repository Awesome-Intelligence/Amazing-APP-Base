const { createStore } = require('../../logic/store.js')
const { wxStorage } = require('../../logic/storage.js')
const zh = require('../../i18n/zh.js')
const zhHant = require('../../i18n/zh-Hant.js')
const en = require('../../i18n/en.js')
const ja = require('../../i18n/ja.js')

// 界面文案跟随系统语言，规则与 native 端 AppLanguage.fromLocale 一致：
// en* → en，ja* → ja，zh-Hant / zh-TW / zh-HK / zh-MO → zh-Hant，其余落 zh 兜底。
// 所有 require 都写成静态路径，小程序的打包器才能静态分析到。
function systemLanguage() {
  if (typeof wx === 'undefined') return '' // Node 里跑契约样例时没有 wx
  try {
    const info = wx.getAppBaseInfo ? wx.getAppBaseInfo() : wx.getSystemInfoSync()
    return (info.language || '').toLowerCase()
  } catch (e) {
    return ''
  }
}

function i18nFor(tag) {
  const lower = (tag || '').toLowerCase().replace(/_/g, '-')
  if (lower.startsWith('ja')) return ja
  if (lower.startsWith('en')) return en
  if (
    lower.startsWith('zh-hant') ||
    lower.startsWith('zh-tw') ||
    lower.startsWith('zh-hk') ||
    lower.startsWith('zh-mo')
  ) return zhHant
  return zh
}

const t = i18nFor(systemLanguage())

// 页面只做「取数据 + 调动作」，逻辑在 logic/ 里 —— 界面不写业务规则。
Page({
  data: {
    todos: [],
    draft: '',
    addText: t.add,
    removeText: t.remove,
    emptyText: t.empty,
    placeholder: t.placeholder,
  },

  onShow() {
    this.refresh()
  },

  refresh() {
    this.setData({ todos: createStore(wxStorage()).items() })
  },

  onDraft(e) {
    this.setData({ draft: e.detail.value })
  },

  onAdd() {
    const draft = this.data.draft
    if (!draft) return
    createStore(wxStorage()).add(draft)
    this.setData({ draft: '' })
    this.refresh()
  },

  onRemove(e) {
    createStore(wxStorage()).remove(e.currentTarget.dataset.id)
    this.refresh()
  },
})
