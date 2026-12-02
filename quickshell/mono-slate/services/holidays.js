.pragma library

// Croatian public holidays (Zakon o blagdanima, as amended 2019) and common
// observances, computed offline for any year.

// Gregorian Easter Sunday (Anonymous / Meeus algorithm).
function easter(y) {
    const a = y % 19, b = Math.floor(y / 100), c = y % 100;
    const d = Math.floor(b / 4), e = b % 4, f = Math.floor((b + 8) / 25);
    const g = Math.floor((b - f + 1) / 3), h = (19 * a + b - d - g + 15) % 30;
    const i = Math.floor(c / 4), k = c % 4, l = (32 + 2 * e + 2 * i - h - k) % 7;
    const m = Math.floor((a + 11 * h + 22 * l) / 451);
    const month = Math.floor((h + l - 7 * m + 114) / 31) - 1;
    const day = (h + l - 7 * m + 114) % 31 + 1;
    return new Date(y, month, day);
}

function nthSunday(y, m, n) {
    const first = 1 + (7 - new Date(y, m, 1).getDay()) % 7;
    return new Date(y, m, first + (n - 1) * 7);
}

// [{ date: Date, name, kind: "holiday" | "observance" }]
function forYear(y, publicHolidays, observances) {
    const out = [];
    const add = (date, name, kind) => out.push({ date, name, kind });
    const ea = easter(y);
    const fromEaster = n => new Date(y, ea.getMonth(), ea.getDate() + n);

    if (publicHolidays) {
        add(new Date(y, 0, 1), "New Year's Day", "holiday");
        add(new Date(y, 0, 6), "Epiphany", "holiday");
        add(ea, "Easter Sunday", "holiday");
        add(fromEaster(1), "Easter Monday", "holiday");
        add(new Date(y, 4, 1), "Labour Day", "holiday");
        add(new Date(y, 4, 30), "Statehood Day", "holiday");
        add(fromEaster(60), "Corpus Christi", "holiday");
        add(new Date(y, 5, 22), "Anti-Fascist Struggle Day", "holiday");
        add(new Date(y, 7, 5), "Victory and Homeland Thanksgiving Day", "holiday");
        add(new Date(y, 7, 15), "Assumption of Mary", "holiday");
        add(new Date(y, 10, 1), "All Saints' Day", "holiday");
        add(new Date(y, 10, 18), "Remembrance Day", "holiday");
        add(new Date(y, 11, 25), "Christmas Day", "holiday");
        add(new Date(y, 11, 26), "St. Stephen's Day", "holiday");
    }
    if (observances) {
        add(new Date(y, 1, 14), "Valentine's Day", "observance");
        add(fromEaster(-47), "Shrove Tuesday", "observance");
        add(fromEaster(-46), "Ash Wednesday", "observance");
        add(new Date(y, 2, 8), "International Women's Day", "observance");
        add(new Date(y, 2, 19), "Father's Day", "observance");
        add(fromEaster(-7), "Palm Sunday", "observance");
        add(fromEaster(-2), "Good Friday", "observance");
        add(nthSunday(y, 4, 2), "Mother's Day", "observance");
        add(fromEaster(49), "Pentecost", "observance");
        add(new Date(y, 9, 31), "Halloween", "observance");
        add(new Date(y, 10, 2), "All Souls' Day", "observance");
        add(new Date(y, 11, 6), "St. Nicholas Day", "observance");
        add(new Date(y, 11, 24), "Christmas Eve", "observance");
        add(new Date(y, 11, 31), "New Year's Eve", "observance");
    }
    return out;
}
