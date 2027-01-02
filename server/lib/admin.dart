/// Verwaltung im Browser, nur auf dem Rechner, auf dem der Server läuft.
library;

import 'dart:async';

/// Was die Verwaltung an der Ablage sehen und ändern darf.
abstract class AdminStore {
  /// Listen `claims`, `reports`, `photos` (gemeldete) und `machines`.
  FutureOr<Map<String, dynamic>> adminData();

  /// false, wenn es die Aktion oder den Eintrag nicht gibt.
  FutureOr<bool> adminAction(String action, int id);
}

/// Seite ohne fremde Quellen. Fremde Texte werden nur über textContent eingesetzt.
String adminPage(String nonce) => '''
<!doctype html>
<html lang="de">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Vendifind Verwaltung</title>
<style nonce="$nonce">
body{font:16px system-ui,sans-serif;background:#121212;color:#eee;max-width:720px;margin:auto;padding:16px}
h1{color:#4be3b0}article{background:#1e1e1e;border-radius:12px;padding:12px;margin:8px 0}
p{margin:4px 0;white-space:pre-wrap;overflow-wrap:anywhere}small{color:#aaa}
button{font:inherit;margin:4px 8px 0 0;padding:6px 14px;border-radius:20px;border:1px solid #4be3b0;background:none;color:#eee}
img{max-width:100%;border-radius:8px}
</style>
<h1>Vendifind Verwaltung</h1>
<p id="info">Lädt …</p>
<main id="list"></main>
<script nonce="$nonce">
"use strict";
if (location.hash.length > 1) {
  sessionStorage.setItem("key", location.hash.slice(1));
  history.replaceState(null, "", location.pathname);
}
const headers = {"Authorization": "Bearer " + sessionStorage.getItem("key")};
const info = document.getElementById("info"), list = document.getElementById("list");

function element(tag, text, parent) {
  const e = document.createElement(tag);
  e.textContent = text;
  parent.appendChild(e);
  return e;
}

async function act(action, id, question) {
  if (question && !confirm(question)) return;
  const response = await fetch("/admin/action", {
    method: "POST",
    headers: {...headers, "Content-Type": "application/json"},
    body: JSON.stringify({action, id})
  });
  if (!response.ok) alert("Hat nicht geklappt.");
  load();
}

function section(title, rows, fill) {
  element("h2", title + " (" + rows.length + ")", list);
  for (const row of rows) fill(row, element("article", "", list));
}

function button(card, label, action, id, question) {
  element("button", label, card).onclick = () => act(action, id, question);
}

async function load() {
  const response = await fetch("/admin/data", {headers});
  if (!response.ok) {
    info.textContent = "Kein Zugang. Öffne den Link, den der Server beim Start anzeigt.";
    return;
  }
  const data = await response.json();
  info.textContent = "Nur auf diesem Rechner erreichbar.";
  list.textContent = "";
  section("Betreiber-Anfragen", data.claims, (c, card) => {
    element("p", c.name + " – " + c.email, card);
    element("p", c.note, card);
    element("small", c.status === "approved" ? "Bestätigt" : "Wartet", card);
    element("br", "", card);
    if (c.status !== "approved") {
      button(card, "Bestätigen", "claim-approve", c.id, "Hast du diese Person geprüft?");
    }
    button(card, "Ablehnen / entziehen", "claim-reject", c.id);
  });
  section("Meldungen", data.reports, (r, card) => {
    element("p", r.name, card);
    element("p", r.text, card);
    button(card, "Erledigt", "report-done", r.id);
  });
  section("Gemeldete Fotos", data.photos, (p, card) => {
    const image = element("img", "", card);
    fetch("/admin/photo/" + p.id, {headers})
      .then(r => r.blob())
      .then(b => image.src = URL.createObjectURL(b));
    element("p", p.reports + " Meldung(en)", card);
    button(card, "Löschen", "photo-delete", p.id, "Foto endgültig löschen?");
    button(card, "Behalten", "photo-keep", p.id);
  });
  section("Eingetragene Automaten (neueste 100)", data.machines, (m, card) => {
    element("p", m.name, card);
    element("small", m.category + " · " + m.lat.toFixed(5) + ", " + m.lon.toFixed(5), card);
    element("br", "", card);
    button(card, "Löschen", "machine-delete", m.row,
      "Automat samt Preisen und Fotos endgültig löschen?");
  });
}
load();
</script>
</html>
''';
