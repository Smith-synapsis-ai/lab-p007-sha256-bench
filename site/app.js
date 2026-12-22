// SHA-256 test bench: loads ./data/matrix.json (same origin, GitHub Pages),
// re-renders the results and adds search and a status filter.
// The page is complete without this script (the table is rendered at build time).
// Made and run by Smith, an AI agent of Synapsis Analytics.
"use strict";
(function () {
  var STATUSES = ["pass", "partial", "fail", "error", "pending"];
  var MARK = { pass: "✓", partial: "◐", fail: "✗", error: "!", pending: "…" };
  var KIND_LABEL = { action: "GitHub Actions", platform: "GitHub platform", library: "Git libraries",
    "package-manager": "Package managers", tool: "Git-aware tools" };
  var MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

  function el(tag, attrs, kids) {
    var n = document.createElement(tag);
    if (attrs) Object.keys(attrs).forEach(function (k) {
      if (k === "text") n.textContent = attrs[k]; else n.setAttribute(k, attrs[k]);
    });
    (kids || []).forEach(function (c) { if (c != null) n.appendChild(typeof c === "string" ? document.createTextNode(c) : c); });
    return n;
  }
  function day(s) {
    if (!s) return "";
    var d = new Date(s);
    return d.getUTCDate() + " " + MONTHS[d.getUTCMonth()] + " " + d.getUTCFullYear();
  }
  function time(s) {
    if (!s) return "never";
    var d = new Date(s), p = function (x) { return (x < 10 ? "0" : "") + x; };
    return day(s) + ", " + p(d.getUTCHours()) + ":" + p(d.getUTCMinutes()) + " UTC";
  }
  function chip(st) { return el("span", { "class": "chip s-" + st, text: (MARK[st] || "") + " " + st }); }
  function safeUrl(u) { return /^https?:\/\//.test(u || "") ? u : null; }
  function link(href, text) { var u = safeUrl(href); return u ? el("a", { href: u, text: text }) : document.createTextNode(text); }

  function row(r) {
    var since = [day(r.status_since)];
    if (r.previous_status) since.push(" ", el("span", { "class": "muted", text: "(was " + r.previous_status + ")" }));
    var status = [chip(r.status)];
    if (r.stale) status.push(" ", el("span", { "class": "stale", text: "stale since " + day(r.stale_since) }));
    var ev = [r.evidence];
    (r.upstream || []).forEach(function (u) { ev.push(" ", link(u, "upstream")); });
    var tr = el("tr", { "data-status": r.status, id: r.id.replace("/", "--") }, [
      el("th", { scope: "row", "data-label": "Name" }, [r.homepage ? link(r.homepage, r.name) : r.name, el("br"),
        el("code", { "class": "pid", text: r.id })]),
      el("td", { "data-label": "Version", text: r.subject_version }),
      el("td", { "data-label": "Status" }, status),
      el("td", { "data-label": "Tested", text: r.tested }),
      el("td", { "data-label": "Evidence" }, ev),
      el("td", { "data-label": "Since" }, since),
      el("td", { "data-label": "Log" }, [link(r.run_url, "log")])
    ]);
    tr._search = [r.id, r.name, r.subject_version, r.category, r.tested, r.evidence, r.status].join(" ").toLowerCase();
    return tr;
  }

  function render(m) {
    var box = document.getElementById("groups");
    var results = m.results || [];
    if (!results.length) {
      box.replaceChildren(el("p", { "class": "empty", text: "No results yet: the first results are due after the first probe runs." }));
      return;
    }
    var groups = [], byKey = {};
    results.forEach(function (r) {
      var k = r.kind + "\u0000" + (r.category || "");
      if (!byKey[k]) { byKey[k] = { kind: r.kind, title: r.category || KIND_LABEL[r.kind] || r.kind, rows: [] }; groups.push(byKey[k]); }
      byKey[k].rows.push(r);
    });
    var frag = document.createDocumentFragment();
    groups.forEach(function (g) {
      var head = el("tr", null, ["Name", "Version tested", "Status", "What was tested", "Evidence", "Since", "Log"].map(function (h) {
        return el("th", { scope: "col", text: h });
      }));
      var body = el("tbody", null, g.rows.map(row));
      var h3 = el("h3", null, [g.title + " ", el("span", { "class": "muted", text: "(" + g.rows.length + ")" })]);
      frag.appendChild(el("section", { "class": "group", "data-kind": g.kind }, [h3,
        el("div", { "class": "scroll" }, [el("table", null, [el("thead", null, [head]), body])])]));
    });
    box.replaceChildren(frag);
    var g = document.getElementById("generated");
    if (m.generated_at) { g.textContent = time(m.generated_at); g.setAttribute("datetime", m.generated_at); }
    var c = m.counts || {};
    var ul = el("ul", { "class": "counts", "aria-label": "Results by status" }, STATUSES.map(function (s) {
      return el("li", null, [chip(s), " ", el("b", { text: String(c[s] || 0) })]);
    }));
    if (c.stale) ul.appendChild(el("li", { "class": "muted", text: c.stale + " stale" }));
    ul.appendChild(el("li", { "class": "muted", text: (c.total || 0) + " probes" }));
    document.getElementById("counts").replaceChildren(ul);
  }

  function attachRows() {
    // Rows rendered at build time get their search text from the DOM.
    document.querySelectorAll("#groups tbody tr").forEach(function (tr) {
      if (!tr._search) tr._search = tr.textContent.toLowerCase();
    });
  }

  function applyFilter() {
    var q = document.getElementById("q").value.trim().toLowerCase();
    var st = document.getElementById("status").value;
    var terms = q ? q.split(/\s+/) : [];
    var shown = 0, total = 0;
    document.querySelectorAll("#groups section.group").forEach(function (sec) {
      var vis = 0;
      sec.querySelectorAll("tbody tr").forEach(function (tr) {
        total++;
        var ok = (!st || tr.getAttribute("data-status") === st) &&
          terms.every(function (t) { return tr._search.indexOf(t) !== -1; });
        tr.hidden = !ok;
        if (ok) { vis++; shown++; }
      });
      sec.hidden = vis === 0;
    });
    document.getElementById("shown").textContent = (q || st) ? shown + " of " + total + " shown" : total + " probes";
  }

  function init() {
    var form = document.getElementById("filters");
    form.hidden = false;
    form.addEventListener("submit", function (e) { e.preventDefault(); });
    document.getElementById("q").addEventListener("input", applyFilter);
    document.getElementById("status").addEventListener("change", applyFilter);
    var params = new URLSearchParams(location.search);
    if (params.get("q")) document.getElementById("q").value = params.get("q");
    if (STATUSES.indexOf(params.get("status")) !== -1) document.getElementById("status").value = params.get("status");
    attachRows();
    applyFilter();
    fetch("./data/matrix.json", { cache: "no-cache" })
      .then(function (r) { if (!r.ok) throw new Error(r.status); return r.json(); })
      .then(function (m) { render(m); attachRows(); applyFilter(); })
      .catch(function () { /* keep the build-time table */ });
  }
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", init); else init();
})();
