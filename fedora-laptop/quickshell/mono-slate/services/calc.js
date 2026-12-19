.pragma library

// Safe arithmetic evaluator for the launcher. No eval(): a small
// recursive-descent parser over a fixed grammar.
//
//   expr   := term (('+' | '-') term)*
//   term   := unary (('*' | '/' | '%') unary)*
//   unary  := ('-' | '+') unary | power      (so -3^2 = -9)
//   power  := atom ('^' unary)?              (right associative, 2^-1 = 0.5)
//   atom   := number | '(' expr ')' | func '(' expr ')' | const
//
// Returns null when the input isn't a complete expression, so ordinary
// search text never produces a result row.

const FUNCS = {
    sqrt: Math.sqrt, abs: Math.abs, round: Math.round, floor: Math.floor, ceil: Math.ceil,
    sin: Math.sin, cos: Math.cos, tan: Math.tan, ln: Math.log, log: Math.log10, exp: Math.exp,
};
const CONSTS = { pi: Math.PI, e: Math.E };

function tokenize(src) {
    const out = [];
    let i = 0;
    while (i < src.length) {
        const c = src[i];
        if (c === " ") { i++; continue; }
        if ((c >= "0" && c <= "9") || c === ".") {
            let j = i;
            while (j < src.length && /[0-9._]/.test(src[j])) j++;
            const n = Number(src.slice(i, j).replace(/_/g, ""));
            if (isNaN(n)) return null;
            out.push({ t: "n", v: n });
            i = j;
        } else if (/[a-z]/i.test(c)) {
            let j = i;
            while (j < src.length && /[a-z0-9]/i.test(src[j])) j++;
            out.push({ t: "id", v: src.slice(i, j).toLowerCase() });
            i = j;
        } else if ("+-*/%^()".includes(c)) {
            out.push({ t: c });
            i++;
        } else if (c === "×") { out.push({ t: "*" }); i++; }
        else if (c === "÷") { out.push({ t: "/" }); i++; }
        else return null;
    }
    return out;
}

function evaluate(src) {
    const toks = tokenize(src.trim());
    if (!toks || toks.length === 0) return null;

    // Require at least one operator or function: a bare number isn't a calculation.
    if (!toks.some(t => "+-*/%^".includes(t.t) || (t.t === "id" && t.v in FUNCS))) return null;

    let p = 0;
    const peek = () => toks[p];
    const eat = t => (toks[p] && toks[p].t === t) ? toks[p++] : null;

    function expr() {
        let v = term();
        for (;;) {
            if (eat("+")) v += term();
            else if (eat("-")) v -= term();
            else return v;
        }
    }
    function term() {
        let v = unary();
        for (;;) {
            if (eat("*")) v *= unary();
            else if (eat("/")) v /= unary();
            else if (eat("%")) v %= unary();
            else return v;
        }
    }
    function unary() {
        if (eat("-")) return -unary();
        if (eat("+")) return unary();
        return power();
    }
    function power() {
        const b = atom();
        return eat("^") ? Math.pow(b, unary()) : b;
    }
    function atom() {
        const t = peek();
        if (!t) throw 0;
        if (t.t === "n") { p++; return t.v; }
        if (eat("(")) { const v = expr(); if (!eat(")")) throw 0; return v; }
        if (t.t === "id") {
            p++;
            if (t.v in FUNCS) {
                if (!eat("(")) throw 0;
                const v = expr();
                if (!eat(")")) throw 0;
                return FUNCS[t.v](v);
            }
            if (t.v in CONSTS) return CONSTS[t.v];
        }
        throw 0;
    }

    try {
        const v = expr();
        if (p !== toks.length || !isFinite(v)) return null;
        return v;
    } catch (e) {
        return null;
    }
}

function format(v) {
    if (Number.isInteger(v)) return String(v);
    return Number(v.toPrecision(12)).toString();
}
