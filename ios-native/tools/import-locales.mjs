#!/usr/bin/env node
// Imports the Expo translations into the Swift String Catalog.
//
//   node tools/import-locales.mjs
//
// Reads ../localization/resources.ts (read-only), keeps en + de, skips social keys
// (friends, invites, recommendations, profile, Pro, paywall), converts {{var}} to
// %@ / %lld (positional in values), adds plural variations for {{count}} strings, merges
// tools/locales/app-strings.json (strings the Swift app added) and writes
// Joylogue/Resources/Localizable.xcstrings and InfoPlist/{Dev,Prod}/InfoPlist.xcstrings.
// Keys already in the catalog that come from neither source are kept, so strings Xcode
// extracted from code are never lost.

import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const resourcesPath = join(root, "..", "localization", "resources.ts");
const appStringsPath = join(root, "tools", "locales", "app-strings.json");
const catalogPath = join(root, "Joylogue", "Resources", "Localizable.xcstrings");
// One InfoPlist catalog per environment (a catalog can't expand $(APP_DISPLAY_NAME)); each
// xcconfig excludes the other one via EXCLUDED_SOURCE_FILE_NAMES.
const DISPLAY_NAMES = {
  Dev: { en: "Joylogue Dev", de: "Joylogue Dev" },
  Prod: { en: "Joylogue", de: "Joylogue" },
};
const infoPlistCatalogPath = (environment) =>
  join(root, "Joylogue", "Resources", "InfoPlist", environment, "InfoPlist.xcstrings");

// Social / monetisation keys that were cut (plan §1.4).
const SOCIAL = [/friend/i, /invit/i, /recommend/i, /profile/i, /avatar/i, /\bPro\b/, /paywall/i];
// Placeholders that carry integers; everything else becomes %@.
const INTEGER_PLACEHOLDERS = new Set([
  "count", "current", "total", "percentage", "hours", "weeks", "step", "target",
  "common", "completed", "rated",
]);
const PLACEHOLDER = /\{\{\s*([A-Za-z0-9_]+)\s*\}\}/g;

process.removeAllListeners("warning"); // silence Node's type-stripping notice
const { en, de } = await import(pathToFileURL(resourcesPath).href);

const isSocial = (key) => SOCIAL.some((pattern) => pattern.test(key));
const specifier = (name) => (INTEGER_PLACEHOLDERS.has(name) ? "lld" : "@");
const placeholders = (text) => [...text.matchAll(PLACEHOLDER)].map((match) => match[1]);

/** Converts an i18next string to a format string. `order` gives positional indexes. */
function toFormat(text, order) {
  const escaped = text.replaceAll("%", "%%");
  return escaped.replace(PLACEHOLDER, (_, name) => {
    if (!order) return `%${specifier(name)}`;
    const index = order.indexOf(name);
    if (index === -1) throw new Error(`Unknown placeholder {{${name}}} in "${text}"`);
    return `%${index + 1}$${specifier(name)}`;
  });
}

function unit(value) {
  return { stringUnit: { state: "translated", value } };
}

function localization(keyOrder, value) {
  // Single placeholder → plain specifier; several → positional so translators can reorder.
  return keyOrder.length > 1 ? toFormat(value, keyOrder) : toFormat(value, null);
}

/** Singular sibling of a {{count}} key, e.g. "{{count}} games" → "{{count}} game". */
function singularSibling(key, source) {
  const words = key.split(" ");
  for (let index = 0; index < words.length; index += 1) {
    if (!/[A-Za-z]s$/.test(words[index])) continue;
    const candidate = [...words.slice(0, index), words[index].slice(0, -1), ...words.slice(index + 1)]
      .join(" ");
    if (candidate !== key && candidate in source) return candidate;
  }
  return null;
}

const imported = {};
const consumedSingulars = new Set();
const keys = Object.keys(en).filter((key) => !isSocial(key) && !isSocial(en[key]));

for (const key of keys) {
  const order = placeholders(key);
  if (order.length === 1 && order[0] === "count") {
    const sibling = singularSibling(key, en);
    if (sibling) consumedSingulars.add(sibling);
  }
}

let pluralCount = 0;
for (const key of keys) {
  if (consumedSingulars.has(key)) continue;
  const order = placeholders(key);
  const catalogKey = toFormat(key, null);
  const entry = { extractionState: "manual", localizations: {} };

  if (order.length === 1 && order[0] === "count") {
    const sibling = singularSibling(key, en);
    for (const [language, table] of [["en", en], ["de", de]]) {
      const other = table[key] ?? en[key];
      const one = sibling ? (table[sibling] ?? en[sibling]) : other;
      entry.localizations[language] = {
        variations: {
          plural: {
            one: unit(toFormat(one, null)),
            other: unit(toFormat(other, null)),
          },
        },
      };
    }
    pluralCount += 1;
  } else {
    entry.localizations.en = unit(localization(order, en[key]));
    if (typeof de[key] === "string" && de[key].length > 0) {
      entry.localizations.de = unit(localization(order, de[key]));
    }
  }
  imported[catalogKey] = entry;
}

// Strings added by the Swift app (not in the Expo catalog).
const appStrings = JSON.parse(readFileSync(appStringsPath, "utf8"));
for (const [key, value] of Object.entries(appStrings.strings)) {
  const entry = { extractionState: "manual", localizations: { en: unit(value.en), de: unit(value.de) } };
  if (value.comment) entry.comment = value.comment;
  imported[key] = entry;
}

// Keep entries that only exist in the current catalog (e.g. extracted by Xcode).
const existing = existsSync(catalogPath) ? JSON.parse(readFileSync(catalogPath, "utf8")).strings : {};
const strings = { ...imported };
let kept = 0;
for (const [key, entry] of Object.entries(existing)) {
  if (!(key in strings)) {
    strings[key] = entry;
    kept += 1;
  }
}

function sorted(object) {
  if (Array.isArray(object)) return object.map(sorted);
  if (object && typeof object === "object") {
    return Object.fromEntries(
      Object.keys(object).sort((a, b) => (a < b ? -1 : a > b ? 1 : 0)).map((key) => [key, sorted(object[key])]),
    );
  }
  return object;
}

/** Xcode's xcstrings formatting: 2-space indent and " : " separators. */
function xcstrings(object) {
  return JSON.stringify(sorted(object), null, 2).replace(/^(\s*"(?:[^"\\]|\\.)*"): /gm, "$1 : ") + "\n";
}

writeFileSync(catalogPath, xcstrings({ sourceLanguage: "en", strings, version: "1.0" }));

// InfoPlist.xcstrings: localized display name per environment.
for (const [environment, names] of Object.entries(DISPLAY_NAMES)) {
  writeFileSync(
    infoPlistCatalogPath(environment),
    xcstrings({
      sourceLanguage: "en",
      strings: {
        CFBundleDisplayName: {
          comment: `Home Screen name of the ${environment} app.`,
          extractionState: "manual",
          localizations: { en: unit(names.en), de: unit(names.de) },
        },
      },
      version: "1.0",
    }),
  );
}

const skipped = Object.keys(en).length - keys.length;
console.log(
  `Localizable.xcstrings: ${Object.keys(strings).length} keys ` +
    `(${keys.length - consumedSingulars.size} from Expo, ${pluralCount} with plurals, ` +
    `${Object.keys(appStrings.strings).length} app strings, ${kept} kept), ${skipped} social keys skipped.`,
);
