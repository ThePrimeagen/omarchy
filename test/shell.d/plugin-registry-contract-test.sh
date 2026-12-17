#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

run_node_test <<'JS'
const fs = require('fs')
const registryQml = fs.readFileSync(path.join(root, 'shell/services/PluginRegistry.qml'), 'utf8')
const utilQml = fs.readFileSync(path.join(root, 'shell/Commons/Util.qml'), 'utf8')
function fn(source, name) {
  const match = source.match(new RegExp(`function ${name}\\([^)]*\\) \\{[^]*?\\n  \\}`))
  if (!match) fail(`PluginRegistry.qml defines ${name}`)
  return match[0]
}
const fileUrl = new Function(fn(utilQml, 'fileUrl') + '\nreturn fileUrl')()
const registry = {
  reloadRevision: 0,
  reloadRoot: '/run/omarchy-plugin-reload',
  pluginsDir: '/home/user/.config/omarchy/plugins',
  firstPartyDir: '/opt/omarchy/shell/plugins'
}
const entryPointUrl = new Function('registry', 'Util',
  fn(registryQml, 'reloadUrlBase') + '\n' + fn(registryQml, 'entryPointUrl') + '\nreturn entryPointUrl')(registry, {
    fileUrl,
    isPlainObject: value => !!value && typeof value === 'object' && !Array.isArray(value)
  })
const manifest = { __sourceDir: registry.pluginsDir + '/acme.weather', entryPoints: { barWidget: 'BarWidget.qml' } }
assertEqual(entryPointUrl(manifest, 'barWidget'), 'file:///home/user/.config/omarchy/plugins/acme.weather/BarWidget.qml', 'entryPointUrl uses live plugin paths before reload')
registry.reloadRevision = 1
const first = entryPointUrl(manifest, 'barWidget')
assertEqual(first, 'file:///run/omarchy-plugin-reload/1/user/acme.weather/BarWidget.qml', 'a reload moves entry points onto a fresh URL base')
assertEqual(first.replace(/BarWidget\.qml$/, 'Panel.qml'), 'file:///run/omarchy-plugin-reload/1/user/acme.weather/Panel.qml', 'sibling QML and JS modules resolve under the same fresh URL base')
registry.reloadRevision = 2
assert(entryPointUrl(manifest, 'barWidget') !== first, 'each reload versions sibling modules again')
const firstParty = { __sourceDir: registry.firstPartyDir + '/panels/weather', entryPoints: { barWidget: 'BarWidget.qml' } }
assertEqual(entryPointUrl(firstParty, 'barWidget'), 'file:///run/omarchy-plugin-reload/2/first/panels/weather/BarWidget.qml', 'first-party plugins reload through the versioned tree too')
JS

require_quickshell "plugin registry contract test"

run_qml_fixture plugin-registry "plugin registry contract checks pass" services Commons
