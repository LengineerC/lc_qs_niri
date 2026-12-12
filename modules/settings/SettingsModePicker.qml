pragma ComponentBehavior: Bound

import qs.common

SettingsChoices {
    options: [
        { value: "light", label: "󰖙  " + I18n.tr("light") },
        { value: "dark", label: "󰖔  " + I18n.tr("dark") }
    ]
    currentValue: Theme.mode
    onChosen: value => Theme.setMode(value)
}
