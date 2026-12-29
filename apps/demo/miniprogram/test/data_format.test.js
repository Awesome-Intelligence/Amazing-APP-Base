// 数据格式跨端契约 —— 小程序端往返测试（零依赖，node --test 跑）。
const test = require('node:test')
const assert = require('node:assert')

const {
  PRIVATE_FIELD_PREFIX,
  isPrivateField,
  normalizeText,
  mergePreservingUnknown,
} = require('../logic/data_format.js')
const { createStore } = require('../logic/store.js')

test('私有字段统一前缀 _：另一端的私有字段被识别但不参与业务', () => {
  assert.strictEqual(PRIVATE_FIELD_PREFIX, '_')
  assert.strictEqual(isPrivateField('_flutterOnly'), true)
  assert.strictEqual(isPrivateField('futureField'), false)
  assert.strictEqual(isPrivateField('title'), false)
})

test('BOM / CRLF / CR 读入规范化', () => {
  assert.strictEqual(normalizeText('﻿a\r\nb\rc\n'), 'a\nb\nc\n')
  assert.strictEqual(normalizeText('plain'), 'plain')
})

test('mergePreservingUnknown 保留未知与私有字段并覆盖已知字段', () => {
  const existing = {
    title: '旧标题',
    futureField: { nested: [1, 2] },
    _localOnly: 'keep-me',
  }
  const merged = mergePreservingUnknown(existing, ['title'], { title: '新标题' })
  assert.deepStrictEqual(merged, {
    futureField: { nested: [1, 2] },
    _localOnly: 'keep-me',
    title: '新标题',
  })
})

test('商店往返：未知字段 / 私有字段在新增、删除后原样保留，业务只认 title', () => {
  const map = {}
  const storage = {
    get: (key) => map[key],
    set: (key, value) => {
      map[key] = value
    },
  }
  // 另一段（Flutter 旧/新版本）写下的待办，带未知字段与私有字段
  storage.set('todos', [
    {
      id: 't1',
      title: '买牛奶',
      futureField: { color: 'blue' },
      _flutterOnly: { remindAt: 1700000000000 },
    },
  ])

  const store = createStore(storage)
  assert.strictEqual(store.summary(), '- 买牛奶') // 私有字段不参与业务
  assert.strictEqual(store.add('写周报'), '已添加：写周报')

  const before = storage.get('todos').find((item) => item.id === 't1')
  assert.deepStrictEqual(before.futureField, { color: 'blue' })
  assert.deepStrictEqual(before._flutterOnly, { remindAt: 1700000000000 })

  assert.strictEqual(store.remove('t2'), '已删除')
  const after = storage.get('todos')[0]
  assert.deepStrictEqual(after.futureField, { color: 'blue' })
  assert.deepStrictEqual(after._flutterOnly, { remindAt: 1700000000000 })
})
