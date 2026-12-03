const root = document.getElementById("map");
const params = new URLSearchParams(location.search);
const map = CS2_MAPS.find((m) => m.id === params.get("id"));

const SVG_NS = "http://www.w3.org/2000/svg";

// SVG öğesi oluşturur; koordinatlar 0–100 arası (radarın yüzdesi).
function svg(tag, attrs = {}, ...children) {
  const node = document.createElementNS(SVG_NS, tag);
  for (const [key, value] of Object.entries(attrs)) if (value != null) node.setAttribute(key, value);
  for (const child of children.flat()) {
    if (child == null) continue;
    node.append(child instanceof Node ? child : document.createTextNode(String(child)));
  }
  return node;
}

const pct = ([x, y]) => [x * 100, y * 100];

const TABS = [
  { id: "info", label: "İnfolar" },
  { id: "A", label: "A bölgesi" },
  { id: "B", label: "B bölgesi" },
  { id: "Mid", label: "Orta" },
];

const TYPES = [
  { id: "smoke", label: "Smoke" },
  { id: "flash", label: "Flash" },
  { id: "molly", label: "Molotof" },
  { id: "he", label: "El bombası" },
];

const duration = (seconds) => `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, "0")}`;

// Seçili atış türü: "all" | "smoke" | "flash" | "molly" | "he" (adres çubuğunda ?tur=…)
let activeType = TYPES.some((type) => type.id === params.get("tur")) ? params.get("tur") : "all";

// Çok katlı haritalarda (Nuke, Vertigo) gösterilen kat: "upper" | "lower" (adres çubuğunda ?kat=alt)
let activeLevel = params.get("kat") === "alt" ? "lower" : "upper";
const levelOf = (item) => item.level || "upper";
const onLevel = (item) => !map.levels || levelOf(item) === activeLevel;

if (!map) {
  showNotice(root, "Harita bulunamadı. Listeden bir harita seç.");
} else {
  document.title = `${map.name} · CS2 · Babuşlar`;
  const initial = TABS.find((t) => t.id.toLowerCase() === (params.get("sekme") || "").toLowerCase())?.id || "info";
  render(initial);
}

function render(tab) {
  const tabs = el(
    "div",
    { class: "chips lane-tabs", role: "group", "aria-label": "Bölüm seç" },
    TABS.map((t) =>
      el(
        "button",
        {
          class: "chip",
          type: "button",
          "aria-pressed": String(t.id === tab),
          onclick: () => {
            const url = new URL(location.href);
            url.searchParams.set("sekme", t.id.toLowerCase());
            history.replaceState(null, "", url);
            render(t.id);
          },
        },
        t.label
      )
    )
  );

  const siteLineups = map.lineups.filter((l) => l.site === tab);
  const content =
    tab === "info"
      ? el("div", {}, levelChips(tab), el("div", { class: "map-layout" }, radar(), calloutPanel()))
      : lineupSections(siteLineups, activeType);

  // Başlık, haritanın oyun içi fotoğrafının üzerinde (şampiyon sayfalarındaki gibi).
  const hero = el(
    "section",
    { class: "champ-hero map-hero" },
    el("div", { class: "champ-hero-body" }, el("h1", {}, map.name), el("p", { class: "map-summary" }, map.summary))
  );
  hero.style.backgroundImage = `url("${map.photo}")`;

  root.replaceChildren(
    ...[
      hero,
      tabs,
      tab === "info" ? null : typeChips(tab, siteLineups),
      content,
    ].filter(Boolean)
  );
}

// Sekmelerin altında tür seçimi: seçilen tür kaydırmadan hemen görünür. Seçim bölgeler arasında korunur.
function typeChips(tab, lineups) {
  const options = [{ id: "all", label: "Tümü" }, ...TYPES];
  return el(
    "div",
    { class: "chips type-chips", role: "group", "aria-label": "Atış türü seç" },
    options.map((type) => {
      const count = type.id === "all" ? lineups.length : lineups.filter((l) => l.type === type.id).length;
      return el(
        "button",
        {
          class: "chip",
          type: "button",
          "aria-pressed": String(type.id === activeType),
          disabled: count ? null : "",
          onclick: () => {
            activeType = type.id;
            const url = new URL(location.href);
            if (type.id === "all") url.searchParams.delete("tur");
            else url.searchParams.set("tur", type.id);
            history.replaceState(null, "", url);
            render(tab);
          },
        },
        type.id === "all" ? null : el("i", { class: `dot ${type.id}` }),
        `${type.label} `,
        el("span", { class: "chip-count" }, count)
      );
    })
  );
}

// Kat seçimi (yalnızca iki katlı haritalarda).
function levelChips(tab) {
  if (!map.levels) return null;
  return el(
    "div",
    { class: "chips type-chips", role: "group", "aria-label": "Kat seç" },
    map.levels.map((level) =>
      el(
        "button",
        {
          class: "chip",
          type: "button",
          "aria-pressed": String(level.id === activeLevel),
          onclick: () => {
            activeLevel = level.id;
            const url = new URL(location.href);
            if (level.id === "lower") url.searchParams.set("kat", "alt");
            else url.searchParams.delete("kat");
            history.replaceState(null, "", url);
            render(tab);
          },
        },
        level.label
      )
    )
  );
}

function radar() {
  const layer = svg("svg", { class: "radar-layer", viewBox: "0 0 100 100", "aria-hidden": "true" });
  const image = map.levels?.find((l) => l.id === activeLevel)?.radar || map.radar;

  // Önce bölge ve doğuş işaretleri, sonra infolar: info yazıları işaretlerin altında kalmasın.
  // Bölge konumu: [x, y] ya da alt kattaysa [x, y, "lower"]. Doğuşlar üst kattadır.
  for (const [site, at] of Object.entries(map.sites)) {
    if (!onLevel({ level: at[2] })) continue;
    const [x, y] = pct(at);
    layer.append(svg("g", { class: "site" }, svg("circle", { cx: x, cy: y, r: 3 }), svg("text", { x, y: y + 1.2 }, site)));
  }
  for (const [side, at] of Object.entries(map.spawns)) {
    if (!onLevel({})) continue;
    const [x, y] = pct(at);
    layer.append(
      svg("g", { class: `spawn ${side.toLowerCase()}` }, svg("rect", { x: x - 3, y: y - 1.8, width: 6, height: 3.6, rx: 1 }), svg("text", { x, y: y + 0.9 }, side))
    );
  }
  for (const c of map.callouts.filter(onLevel)) {
    const [x, y] = pct(c.at);
    layer.append(
      svg(
        "g",
        { class: "callout", "data-name": c.name },
        svg("title", {}, c.name),
        svg("circle", { cx: x, cy: y, r: 0.7 }),
        svg("text", { x, y: y - 1.4 }, c.name)
      )
    );
  }

  return el("div", { class: "radar" }, el("img", { src: image, alt: `${map.name} radar haritası`, width: 1024, height: 1024 }), layer);
}

function calloutPanel() {
  return el(
    "div",
    { class: "build-card map-panel" },
    el("h3", {}, "İnfolar"),
    map.callouts.length ? null : el("p", { class: "tile-sub" }, "Bu haritanın infoları henüz eklenmedi. Radarda doğuş yerleri ve bomba bölgeleri gösteriliyor."),
    el(
      "ul",
      { class: "callout-list" },
      map.callouts.filter(onLevel).map((c) =>
        el(
          "li",
          {
            tabindex: 0,
            onmouseenter: () => highlight(c.name, true),
            onmouseleave: () => highlight(c.name, false),
            onfocus: () => highlight(c.name, true),
            onblur: () => highlight(c.name, false),
          },
          c.name
        )
      )
    )
  );
}

function highlight(name, on) {
  root.querySelector(`.callout[data-name="${CSS.escape(name)}"]`)?.classList.toggle("active", on);
}

// Bölgedeki atışlar türüne göre gruplanır: Smoke, Flash, Molotof. Bir tür seçiliyse yalnızca o gösterilir.
function lineupSections(lineups, onlyType = "all") {
  const types = TYPES.filter((type) => onlyType === "all" || type.id === onlyType);
  if (!lineups.length) return el("p", { class: "notice" }, "Bu bölüm için henüz atış eklenmedi.");
  if (!lineups.some((l) => types.some((type) => type.id === l.type))) {
    return el("p", { class: "notice" }, `Bu bölgede henüz ${types[0].label.toLocaleLowerCase("tr")} atışı yok. Diğer türler için "Tümü"ne bak.`);
  }
  return el(
    "div",
    {},
    types.map((type) => {
      const list = lineups.filter((l) => l.type === type.id);
      if (!list.length) return null;
      return el(
        "section",
        { class: "lineup-section" },
        el("h2", { class: "lineup-title" }, el("i", { class: `dot ${type.id}` }), type.label),
        el("div", { class: "video-grid" }, list.map(lineupCard))
      );
    })
  );
}

// Atış kartı. Video tıklanınca yüklenir; YouTube'da yalnızca atışın olduğu kısım oynar.
function lineupCard(l) {
  const [videoId, start, end] = l.yt || [];
  // Kendi videolarında önizleme, videonun 1. saniyesindeki kare (yalnızca baş kısmı indirilir).
  const poster = l.clip
    ? el("video", { class: "thumb-video", src: `${l.clip}#t=1`, preload: "metadata", muted: "", playsinline: "", "aria-hidden": "true" })
    : el("img", { src: `https://i.ytimg.com/vi/${videoId}/hqdefault.jpg`, alt: "", loading: "lazy" });

  const frame = el(
    "button",
    { class: "video-thumb", type: "button", "aria-label": `${l.name} videosunu oynat` },
    poster,
    el("span", { class: `video-name ${l.type}` }, l.name),
    el("span", { class: "play", "aria-hidden": "true" }, "▶"),
    l.yt ? el("span", { class: "video-time" }, duration(end - start)) : null
  );

  frame.addEventListener("click", () => {
    const player = l.clip
      ? el("video", { class: "video-frame", src: l.clip, controls: "", autoplay: "", playsinline: "" })
      : el("iframe", {
          class: "video-frame",
          src: `https://www.youtube-nocookie.com/embed/${videoId}?start=${start}&end=${end}&autoplay=1&rel=0&modestbranding=1`,
          title: l.name,
          allow: "autoplay; encrypted-media; picture-in-picture; fullscreen",
          allowfullscreen: "",
        });
    frame.replaceWith(player);
  });

  return el(
    "article",
    { class: "build-card video-card" },
    frame,
    el(
      "div",
      { class: "video-info" },
      el("h3", {}, l.name),
      el(
        "p",
        { class: "tile-sub" },
        l.clip
          ? el("span", { class: "badge" }, "Reklamsız")
          : [
              l.by,
              " · ",
              el("a", { href: `https://www.youtube.com/watch?v=${videoId}&t=${start}s`, target: "_blank", rel: "noopener" }, "YouTube'da aç"),
            ]
      )
    )
  );
}