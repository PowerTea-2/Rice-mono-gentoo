import QtQml.Models
// Mock: plain ListModel-less passthrough is enough for previews.
ListModel {
    property var values: []
    onValuesChanged: { clear(); for (let i = 0; i < values.length; i++) append({ modelData: values[i] }); }
}
