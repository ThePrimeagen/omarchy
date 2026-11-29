import QtQuick
import qs.Ui

BarWidget {
  id: root
  moduleName: "omarchy.spacer"

  readonly property int span: settings && settings.size !== undefined && isFinite(Number(settings.size)) && Number(settings.size) > 0 ? Number(settings.size) : 12

  implicitWidth: vertical ? barSize : span
  implicitHeight: vertical ? span : barSize
  visible: span > 0
}
