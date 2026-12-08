(function () {
  const LANG_MAP = {
    en: "English",
    "en-US": "English",
    "en-GB": "English",

    ru: "Russian",
    "ru-RU": "Russian"
  };

  function getPreferredLangName() {
    const requested = new URLSearchParams(window.location.search).get("lang");
    if (requested && LANG_MAP[requested]) return LANG_MAP[requested];
    const browserLangs = navigator.languages && navigator.languages.length
      ? navigator.languages
      : [navigator.language || "en"];

    for (const raw of browserLangs) {
      const normalized = String(raw || "").trim();

      if (LANG_MAP[normalized]) return LANG_MAP[normalized];

      const short = normalized.split("-")[0];
      if (LANG_MAP[short]) return LANG_MAP[short];
    }

    return "English";
  }

  function getValueByKey(items, key, langName) {
    if (!Array.isArray(items) || !key) return "";

    const item = items.find(row => row && row.key === key);
    if (!item || !Array.isArray(item.text)) return "";

    const translation = item.text.find(row => row && row.lang === langName);
    if (!translation || typeof translation.value !== "string") return "";

    return translation.value.trim();
  }

  function buildDictionary(items, langName) {
    const dict = {};

    if (!Array.isArray(items)) return dict;

    for (const item of items) {
      if (!item || !item.key || !Array.isArray(item.text)) continue;

      const translation = item.text.find(row => row && row.lang === langName);
      if (!translation || typeof translation.value !== "string") continue;

      const value = translation.value.trim();
      if (!value) continue;

      dict[item.key] = value;
    }

    return dict;
  }

  function applyTextContent(dict) {
    document.querySelectorAll("[data-i18n]").forEach((el) => {
      const key = el.getAttribute("data-i18n");
      const value = dict[key];
      if (!value) return;
      el.textContent = value;
    });
  }

  function applyAttributes(dict) {
    document.querySelectorAll("[data-i18n-aria-label]").forEach((el) => {
      const key = el.getAttribute("data-i18n-aria-label");
      const value = dict[key];
      if (!value) return;
      el.setAttribute("aria-label", value);
    });

    document.querySelectorAll("[data-i18n-alt]").forEach((el) => {
      const key = el.getAttribute("data-i18n-alt");
      const value = dict[key];
      if (!value) return;
      el.setAttribute("alt", value);
    });

    document.querySelectorAll("[data-i18n-title]").forEach((el) => {
      const key = el.getAttribute("data-i18n-title");
      const value = dict[key];
      if (!value) return;
      el.setAttribute("title", value);
    });

    document.querySelectorAll("[data-i18n-placeholder]").forEach((el) => {
      const key = el.getAttribute("data-i18n-placeholder");
      const value = dict[key];
      if (!value) return;
      el.setAttribute("placeholder", value);
    });
  }

  function applyDocumentMeta(dict, langName) {
    if (dict["landing.meta.title"]) {
      document.title = dict["landing.meta.title"];
    }

    const htmlLang = langName === "Russian" ? "ru" : "en";
    document.documentElement.setAttribute("lang", htmlLang);
  }

  function exposeHelper(items, langName) {
    // Map demo data keeps stable internal labels. Only its visible text is
    // translated, so language never changes the identity of a node or relation.
    const normalize = value => String(value).replace(/\s+/g, " ").trim();
    const textDictionary = new Map();
    for (const item of items) {
      if (!item.key?.startsWith("landing.content.")) continue;
      const ru = item.text?.find(row => row.lang === "Russian")?.value;
      const value = item.text?.find(row => row.lang === langName)?.value;
      if (ru && value) textDictionary.set(normalize(ru), value);
    }
    const text = value => textDictionary.get(normalize(value)) || value;
    function translate(root) {
      if (!root || langName === "Russian") return;
      const walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
      let node;
      while ((node = walker.nextNode())) {
        if (node.parentElement?.closest("script,style,noscript")) continue;
        const raw = node.nodeValue;
        const key = normalize(raw);
        if (textDictionary.has(key)) {
          node.nodeValue = raw.replace(/\S[\s\S]*\S|\S/, textDictionary.get(key));
        }
      }
      const elements = [...(root.querySelectorAll?.("[aria-label],[placeholder],[title],[alt]") || [])];
      if (root.nodeType === 1) elements.unshift(root);
      for (const element of elements) {
        for (const name of ["aria-label", "placeholder", "title", "alt"]) {
          const value = element.getAttribute(name);
          if (value) element.setAttribute(name, text(value));
        }
      }
    }
    window.SotiioLandingI18n = {
      lang: langName,
      t(key, fallback) {
        return getValueByKey(items, key, langName) || fallback || "";
      },
      text,
      translate
    };
  }

  function applyI18n() {
    const items = window.SOTIIO_I18N;
    if (!Array.isArray(items)) return;

    const langName = getPreferredLangName();
    const dict = buildDictionary(items, langName);

    exposeHelper(items, langName);

    if (!Object.keys(dict).length) return;

    applyTextContent(dict);
    applyAttributes(dict);
    applyDocumentMeta(dict, langName);
    window.SotiioLandingI18n.translate(document.body);
    const description = document.querySelector('meta[name="description"]');
    if (description) description.content = window.SotiioLandingI18n.text(description.content);
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", applyI18n);
  } else {
    applyI18n();
  }
})();
