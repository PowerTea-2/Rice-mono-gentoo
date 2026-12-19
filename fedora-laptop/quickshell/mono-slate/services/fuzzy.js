.pragma library

// Fuzzy matcher for short UI strings (application names, keywords).
//
// score(query, text, strict = false) returns 0 for no match, otherwise a
// positive score where higher is better. Both inputs must already be lowercase.
// strict = true accepts only whole-string, prefix and word-start matches; use
// it for descriptive fields, where mid-word hits ("sys-te-m") are noise.
//
// Ranking, strongest first:
//   exact match  >  prefix  >  word-start prefix  >  substring
//   >  subsequence (rewarding word starts and consecutive runs, penalising gaps)

const EXACT = 1000;
const PREFIX = 800;
const WORD_PREFIX = 600;
const SUBSTRING = 400;
const SUBSEQ_BASE = 100;

function isBoundary(text, i) {
    if (i === 0) return true;
    const p = text.charCodeAt(i - 1);
    // space - _ . / ( and camel-ish digits count as word separators
    return p === 32 || p === 45 || p === 95 || p === 46 || p === 47 || p === 40;
}

function score(query, text, strict) {
    if (query.length === 0) return 1;
    if (text.length === 0 || query.length > text.length) return 0;

    if (text === query) return EXACT;
    if (text.startsWith(query)) return PREFIX - (text.length - query.length);

    const at = text.indexOf(query);
    if (at > 0) {
        // Prefer a hit at a word start anywhere in the string.
        let idx = at;
        while (idx !== -1) {
            if (isBoundary(text, idx)) return WORD_PREFIX - idx;
            idx = text.indexOf(query, idx + 1);
        }
        return strict ? 0 : SUBSTRING - at;
    }

    if (strict) return 0;

    // Subsequence: greedy left-to-right, scoring each matched character.
    let s = SUBSEQ_BASE;
    let ti = 0;
    let prev = -2;
    for (let qi = 0; qi < query.length; qi++) {
        const c = query.charCodeAt(qi);
        let found = -1;
        // Prefer the next occurrence that starts a word, if one comes soon.
        for (let j = ti; j < text.length; j++) {
            if (text.charCodeAt(j) !== c) continue;
            if (found === -1) found = j;
            if (isBoundary(text, j)) { found = j; break; }
            if (j - found > 8) break;
        }
        if (found === -1) return 0;
        if (found === prev + 1) s += 12;          // consecutive run
        else s -= Math.min(found - ti, 10);        // gap penalty
        if (isBoundary(text, found)) s += 10;      // word start
        prev = found;
        ti = found + 1;
    }
    return Math.max(1, s);
}
