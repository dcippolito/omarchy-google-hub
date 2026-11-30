.pragma library

var MAX_RECENT = 18
var MAX_CUSTOM = 200

var PLAN_PROFILES = [
  {
    id: "standard",
    label: "Standard (Free)",
    subtitle: "Google Services",
    viewLabel: "",
    chipLabel: "",
    badgeLabel: "",
    statusLabel: "",
    desc: "All Google services with no plan badges"
  },
  {
    id: "one",
    label: "Google One",
    subtitle: "Google One",
    viewLabel: "Google One",
    chipLabel: "One Perks",
    badgeLabel: "ONE",
    statusLabel: "Google One",
    desc: "Pooled storage, backups, and family sharing"
  },
  {
    id: "pro",
    label: "Google AI Pro",
    subtitle: "Google AI Pro",
    viewLabel: "AI Pro",
    chipLabel: "Pro Only",
    badgeLabel: "PRO",
    statusLabel: "AI Pro",
    desc: "Higher Gemini limits, Workspace AI, NotebookLM"
  },
  {
    id: "ultra",
    label: "Google AI Ultra",
    subtitle: "Google AI Ultra",
    viewLabel: "AI Ultra",
    chipLabel: "Ultra Only",
    badgeLabel: "ULTRA",
    statusLabel: "AI Ultra",
    desc: "Highest AI limits, YouTube, Cloud, Home & Health"
  }
]

function normalizePlan(value) {
  var v = String(value || "").trim().toLowerCase()
  for (var i = 0; i < PLAN_PROFILES.length; i++) {
    if (PLAN_PROFILES[i].id === v) return v
  }
  return "standard"
}

function planInfo(planId) {
  var id = normalizePlan(planId)
  for (var i = 0; i < PLAN_PROFILES.length; i++) {
    if (PLAN_PROFILES[i].id === id) return PLAN_PROFILES[i]
  }
  return PLAN_PROFILES[0]
}

function clampStr(value, maxLen) {
  var s = String(value === undefined || value === null ? "" : value).trim()
  if (maxLen && s.length > maxLen) return s.slice(0, maxLen)
  return s
}

function sanitizeColor(value, fallback) {
  var s = clampStr(value, 16)
  if (/^#[0-9a-fA-F]{6}$/.test(s)) return s
  return fallback || "#4285F4"
}

function parseThemeToml(raw) {
  var out = ({})
  if (!raw) return out
  var lines = String(raw).split("\n")
  for (var i = 0; i < lines.length; i++) {
    var m = lines[i].match(/^\s*([A-Za-z0-9_-]+)\s*=\s*["'](#[0-9a-fA-F]{6})["']/)
    if (m) out[m[1]] = m[2]
  }
  return out
}

function hexLuminance(hex) {
  var c = sanitizeColor(hex, "#4285F4")
  function lin(v) { return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) }
  var r = parseInt(c.slice(1, 3), 16) / 255
  var g = parseInt(c.slice(3, 5), 16) / 255
  var b = parseInt(c.slice(5, 7), 16) / 255
  return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
}

function blendHex(aHex, bHex, weightB) {
  var a = sanitizeColor(aHex, "#0f1724")
  var b = sanitizeColor(bHex, "#dce3ec")
  var wa = 1.0 - weightB
  var ar = parseInt(a.slice(1, 3), 16), ag = parseInt(a.slice(3, 5), 16), ab = parseInt(a.slice(5, 7), 16)
  var br = parseInt(b.slice(1, 3), 16), bg = parseInt(b.slice(3, 5), 16), bb = parseInt(b.slice(5, 7), 16)
  function to2(n) {
    var clamped = Math.max(0, Math.min(255, Math.round(n)))
    var s = clamped.toString(16)
    return s.length < 2 ? ("0" + s) : s
  }
  return "#" + to2(ar * wa + br * weightB) + to2(ag * wa + bg * weightB) + to2(ab * wa + bb * weightB)
}

function readableBadgeColor(hex, isDarkBg) {
  var c = sanitizeColor(hex, "#4285F4")
  var lum = hexLuminance(c)
  if (isDarkBg) {
    if (lum < 0.14) return blendHex(c, "#ffffff", 0.48)
    if (lum < 0.26) return blendHex(c, "#ffffff", 0.30)
    return c
  }
  if (lum > 0.55) return blendHex(c, "#000000", 0.38)
  return c
}

function categoryFallbackColor(catId) {
  switch (catId) {
    case "ai": return "#4F8EF7"
    case "labs": return "#E37400"
    case "workspace": return "#34A853"
    case "dev": return "#1A73E8"
    case "media": return "#E53935"
    case "everyday": return "#00897B"
    case "account": return "#D4AF63"
    default: return "#4285F4"
  }
}

function badgeFromName(name) {
  var clean = clampStr(name, 60)
  if (!clean) return "G"
  var parts = clean.split(/\s+/).filter(function(p) { return p.length > 0 })
  if (parts.length >= 2) {
    return (parts[0].charAt(0) + parts[1].charAt(0)).toUpperCase()
  }
  return clean.slice(0, 2)
}

function slugifyId(name) {
  var base = clampStr(name, 60).toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "")
  return base || "custom"
}

function isSafeWebUrl(target) {
  var s = clampStr(target, 2048)
  if (!s || /[\s\x00-\x1f]/.test(s)) return false
  return /^https?:\/\/[^\s]+$/i.test(s)
}

function isSafeCommandName(target) {
  var s = clampStr(target, 256)
  if (!s) return false
  return /^[A-Za-z0-9._/@:+-]+$/.test(s)
}

function isSafeTarget(kind, target) {
  if (kind === "web") return isSafeWebUrl(target)
  if (kind === "local" || kind === "terminal") return isSafeCommandName(target)
  return false
}

function displayTarget(kind, target) {
  var raw = clampStr(target, 2048)
  if (kind === "local") return raw
  if (kind === "terminal") return "terminal · " + raw
  var m = raw.match(/^https?:\/\/([^\/?#]+)([^?#]*)/i)
  if (!m) return raw
  var host = m[1]
  if (host.toLowerCase().indexOf("www.") === 0) host = host.slice(4)
  var path = m[2] || ""
  while (path.length > 1 && path.charAt(path.length - 1) === "/") {
    path = path.slice(0, -1)
  }
  if (path === "/app" || path === "/web") path = ""
  if (path && path !== "/" && path.length <= 24) return host + path
  return host
}

function uniqueStringList(arr, limit) {
  if (!Array.isArray(arr)) return []
  var seen = ({})
  var out = []
  for (var i = 0; i < arr.length; i++) {
    if (typeof arr[i] !== "string") continue
    var s = clampStr(arr[i], 120)
    if (!s || seen[s]) continue
    seen[s] = true
    out.push(s)
    if (limit && out.length >= limit) break
  }
  return out
}

function cloneState(state) {
  var customCopy = []
  var srcCustom = (state && Array.isArray(state.custom)) ? state.custom : []
  for (var i = 0; i < srcCustom.length; i++) {
    var c = srcCustom[i]
    customCopy.push({
      id: c.id,
      name: c.name,
      description: c.description || "",
      category: c.category || "workspace",
      categoryLabel: c.categoryLabel || c.category || "workspace",
      kind: c.kind || "web",
      target: c.target,
      displayTarget: c.displayTarget || displayTarget(c.kind || "web", c.target),
      badge: c.badge || badgeFromName(c.name),
      color: sanitizeColor(c.color, categoryFallbackColor(c.category)),
      plans: Array.isArray(c.plans) ? c.plans.slice() : (c.ultra ? ["one", "pro", "ultra"] : []),
      planPerk: !!(c.planPerk || c.ultra),
      planNote: clampStr(c.planNote || c.ultraNote || "", 64),
      keywords: Array.isArray(c.keywords) ? c.keywords.slice() : [],
      defaultPinned: false,
      custom: true
    })
  }
  return {
    version: 1,
    plan: normalizePlan(state ? state.plan : "standard"),
    openAsWebApp: state ? state.openAsWebApp !== false : true,
    pinned: state && Array.isArray(state.pinned) ? state.pinned.slice() : [],
    recent: state && Array.isArray(state.recent) ? state.recent.slice(0, MAX_RECENT) : [],
    hidden: state && Array.isArray(state.hidden) ? state.hidden.slice() : [],
    custom: customCopy
  }
}

function parseCatalog(raw) {
  var empty = { categories: [], categoryMap: ({}), services: [], localBinaries: [] }
  if (!raw) return empty
  var parsed
  try { parsed = JSON.parse(raw) } catch (e) { return empty }
  if (!parsed || typeof parsed !== "object") return empty

  var categories = []
  var categoryMap = ({})
  var rawCats = Array.isArray(parsed.categories) ? parsed.categories : []
  for (var i = 0; i < rawCats.length; i++) {
    var c = rawCats[i]
    if (!c || typeof c !== "object") continue
    var cid = clampStr(c.id, 40)
    var label = clampStr(c.label, 80) || cid
    var icon = clampStr(c.icon, 8) || "󰊭"
    if (!cid) continue
    var catObj = { id: cid, label: label, icon: icon }
    categories.push(catObj)
    categoryMap[cid] = catObj
  }

  var services = []
  var localBins = []
  var seenBins = ({})
  var rawSvcs = Array.isArray(parsed.services) ? parsed.services : []
  for (var j = 0; j < rawSvcs.length; j++) {
    var s = rawSvcs[j]
    if (!s || typeof s !== "object") continue
    var sid = clampStr(s.id, 80)
    var name = clampStr(s.name, 120)
    var kind = clampStr(s.kind, 16) || "web"
    var target = clampStr(s.target, 2048)
    var cat = clampStr(s.category, 40) || "workspace"
    if (!sid || !name || !isSafeTarget(kind, target)) continue
    var plans = uniqueStringList(s.plans, 8)
    if (kind !== "web" && !seenBins[target]) {
      seenBins[target] = true
      localBins.push(target)
    }
    services.push({
      id: sid,
      name: name,
      description: clampStr(s.description, 240),
      category: cat,
      categoryLabel: categoryMap[cat] ? categoryMap[cat].label : cat,
      kind: kind,
      target: target,
      displayTarget: displayTarget(kind, target),
      badge: clampStr(s.badge, 4) || badgeFromName(name),
      color: sanitizeColor(s.color, categoryFallbackColor(cat)),
      plans: plans,
      oneNote: clampStr(s.oneNote, 64),
      proNote: clampStr(s.proNote, 64),
      ultraNote: clampStr(s.ultraNote, 64),
      keywords: uniqueStringList(s.keywords, 24),
      defaultPinned: !!s.defaultPinned,
      custom: false
    })
  }

  return { categories: categories, categoryMap: categoryMap, services: services, localBinaries: localBins }
}

function defaultPinnedFromCatalog(catalog) {
  var out = []
  var svcs = (catalog && catalog.services) || []
  for (var i = 0; i < svcs.length; i++) {
    if (svcs[i].defaultPinned) out.push(svcs[i].id)
  }
  return out
}

function parseState(raw, catalog) {
  var fallbackPinned = defaultPinnedFromCatalog(catalog)
  var base = {
    version: 1,
    plan: "standard",
    openAsWebApp: true,
    pinned: fallbackPinned,
    recent: [],
    hidden: [],
    custom: []
  }
  if (!raw || !String(raw).trim()) return base

  var parsed
  try { parsed = JSON.parse(raw) } catch (e) { return base }
  if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) return base

  var catMap = (catalog && catalog.categoryMap) || ({})
  var custom = []
  var rawCustom = Array.isArray(parsed.custom) ? parsed.custom : []
  for (var i = 0; i < rawCustom.length && custom.length < MAX_CUSTOM; i++) {
    var item = rawCustom[i]
    if (!item || typeof item !== "object") continue
    var id = clampStr(item.id, 80)
    var name = clampStr(item.name, 120)
    var kind = clampStr(item.kind, 16) || "web"
    var target = clampStr(item.target, 2048)
    var cat = clampStr(item.category, 40) || "workspace"
    if (!id || !name || !isSafeTarget(kind, target)) continue
    var perk = !!(item.planPerk || item.ultra)
    var note = clampStr(item.planNote || item.ultraNote || "", 64)
    custom.push({
      id: id,
      name: name,
      description: clampStr(item.description, 240),
      category: cat,
      categoryLabel: catMap[cat] ? catMap[cat].label : cat,
      kind: kind,
      target: target,
      displayTarget: displayTarget(kind, target),
      badge: clampStr(item.badge, 4) || badgeFromName(name),
      color: sanitizeColor(item.color, categoryFallbackColor(cat)),
      plans: perk ? ["one", "pro", "ultra"] : [],
      planPerk: perk,
      planNote: note,
      keywords: uniqueStringList(item.keywords, 24),
      defaultPinned: false,
      custom: true
    })
  }

  return {
    version: 1,
    plan: normalizePlan(parsed.plan),
    openAsWebApp: typeof parsed.openAsWebApp === "boolean" ? parsed.openAsWebApp : true,
    pinned: Array.isArray(parsed.pinned) ? uniqueStringList(parsed.pinned, 200) : fallbackPinned,
    recent: uniqueStringList(parsed.recent, MAX_RECENT),
    hidden: uniqueStringList(parsed.hidden, 200),
    custom: custom
  }
}

function serializeState(state) {
  var customOut = []
  var custom = (state && Array.isArray(state.custom)) ? state.custom : []
  for (var i = 0; i < custom.length; i++) {
    var c = custom[i]
    var perk = !!(c.planPerk || c.ultra)
    var note = clampStr(c.planNote || c.ultraNote || "", 64)
    customOut.push({
      id: c.id,
      name: c.name,
      description: c.description || "",
      category: c.category || "workspace",
      kind: c.kind || "web",
      target: c.target,
      badge: c.badge || badgeFromName(c.name),
      color: sanitizeColor(c.color, categoryFallbackColor(c.category)),
      ultra: perk,
      ultraNote: note,
      planPerk: perk,
      planNote: note,
      keywords: Array.isArray(c.keywords) ? c.keywords : []
    })
  }

  return JSON.stringify({
    version: 1,
    plan: normalizePlan(state ? state.plan : "standard"),
    openAsWebApp: state ? state.openAsWebApp !== false : true,
    pinned: state && Array.isArray(state.pinned) ? state.pinned : [],
    recent: state && Array.isArray(state.recent) ? state.recent.slice(0, MAX_RECENT) : [],
    hidden: state && Array.isArray(state.hidden) ? state.hidden : [],
    custom: customOut
  }, null, 4) + "\n"
}

function categoryLabelForPlan(cat, planId) {
  if (!cat) return ""
  if (cat.id === "ai") {
    if (planId === "ultra") return "AI & Ultra"
    if (planId === "pro") return "AI & Pro"
    return "AI"
  }
  return cat.label
}

function resolveTierForEntry(entry, planId) {
  var plan = normalizePlan(planId)
  if (plan === "standard") {
    return { included: false, badge: "", note: "" }
  }
  if (entry.custom) {
    if (!entry.planPerk) return { included: false, badge: "", note: "" }
    var pInfo = planInfo(plan)
    return {
      included: true,
      badge: pInfo.badgeLabel,
      note: entry.planNote || ("Included with " + pInfo.subtitle)
    }
  }
  var plans = Array.isArray(entry.plans) ? entry.plans : []
  if (plans.indexOf(plan) === -1) {
    return { included: false, badge: "", note: "" }
  }
  var info = planInfo(plan)
  var note = ""
  if (plan === "one") note = entry.oneNote || ""
  else if (plan === "pro") note = entry.proNote || ""
  else if (plan === "ultra") note = entry.ultraNote || ""
  return { included: true, badge: info.badgeLabel, note: note }
}

function activeServices(catalog, state, installedBins) {
  var plan = normalizePlan(state ? state.plan : "standard")
  var hiddenSet = ({})
  var hidden = (state && state.hidden) || []
  for (var i = 0; i < hidden.length; i++) hiddenSet[hidden[i]] = true

  var pinnedSet = ({})
  var pinned = (state && state.pinned) || []
  for (var p = 0; p < pinned.length; p++) pinnedSet[pinned[p]] = p

  var checkBins = installedBins !== undefined && installedBins !== null
  var catMap = (catalog && catalog.categoryMap) || ({})
  var out = []
  var builtins = (catalog && catalog.services) || []
  for (var j = 0; j < builtins.length; j++) {
    var b = builtins[j]
    if (hiddenSet[b.id]) continue
    // Built-in local/terminal apps only appear when detected on PATH.
    if (checkBins && b.kind !== "web" && !installedBins[b.target]) continue
    var tier = resolveTierForEntry(b, plan)
    var catObj = catMap[b.category]
    out.push({
      id: b.id,
      name: b.name,
      description: b.description,
      category: b.category,
      categoryLabel: catObj ? categoryLabelForPlan(catObj, plan) : b.categoryLabel,
      kind: b.kind,
      target: b.target,
      displayTarget: b.displayTarget || displayTarget(b.kind, b.target),
      badge: b.badge,
      color: b.color,
      tierIncluded: tier.included,
      tierBadge: tier.badge,
      tierNote: tier.note,
      keywords: b.keywords,
      custom: false,
      pinned: pinnedSet[b.id] !== undefined,
      pinOrder: pinnedSet[b.id] !== undefined ? pinnedSet[b.id] : 9999,
      catalogOrder: j
    })
  }

  var custom = (state && state.custom) || []
  for (var k = 0; k < custom.length; k++) {
    var c = custom[k]
    var cTier = resolveTierForEntry(c, plan)
    var cCat = catMap[c.category]
    out.push({
      id: c.id,
      name: c.name,
      description: c.description,
      category: c.category,
      categoryLabel: cCat ? categoryLabelForPlan(cCat, plan) : (c.categoryLabel || c.category),
      kind: c.kind,
      target: c.target,
      displayTarget: c.displayTarget || displayTarget(c.kind, c.target),
      badge: c.badge,
      color: c.color,
      tierIncluded: cTier.included,
      tierBadge: cTier.badge,
      tierNote: cTier.note,
      keywords: c.keywords,
      custom: true,
      pinned: pinnedSet[c.id] !== undefined,
      pinOrder: pinnedSet[c.id] !== undefined ? pinnedSet[c.id] : 9999,
      catalogOrder: builtins.length + k
    })
  }

  return out
}

function matchesQuery(entry, query) {
  var trimmed = clampStr(query, 160).toLowerCase()
  if (!trimmed) return true

  var tokens = trimmed.split(/\s+/).filter(function(t) { return t.length > 0 })
  var hay = (
    entry.name + " " +
    entry.id + " " +
    entry.description + " " +
    entry.tierNote + " " +
    entry.tierBadge + " " +
    entry.target + " " +
    entry.category + " " +
    entry.categoryLabel + " " +
    (entry.keywords ? entry.keywords.join(" ") : "") + " " +
    (entry.pinned ? "pinned favorite" : "")
  ).toLowerCase()

  for (var i = 0; i < tokens.length; i++) {
    if (hay.indexOf(tokens[i]) === -1) return false
  }
  return true
}

function matchScore(entry, query) {
  var q = clampStr(query, 160).toLowerCase()
  if (!q) return 0
  var name = entry.name.toLowerCase()
  var id = entry.id.toLowerCase()
  if (name === q || id === q) return 100
  if (name.indexOf(q) === 0 || id.indexOf(q) === 0) return 80
  if (name.indexOf(q) !== -1) return 60
  if (entry.keywords) {
    for (var i = 0; i < entry.keywords.length; i++) {
      if (String(entry.keywords[i]).toLowerCase().indexOf(q) === 0) return 45
    }
  }
  return 20
}

function buildRecentEntries(pool, state, onlyTier) {
  var byId = ({})
  for (var i = 0; i < pool.length; i++) byId[pool[i].id] = pool[i]
  var recents = (state && state.recent) || []
  var out = []
  for (var j = 0; j < recents.length; j++) {
    var e = byId[recents[j]]
    if (!e) continue
    if (onlyTier && !e.tierIncluded) continue
    out.push(e)
  }
  return out
}

function buildViews(catalog, state, installedBins) {
  var plan = normalizePlan(state ? state.plan : "standard")
  var info = planInfo(plan)
  var pool = activeServices(catalog, state, installedBins)
  var pinnedCount = 0
  var tierCount = 0
  var catCounts = ({})
  for (var i = 0; i < pool.length; i++) {
    if (pool[i].pinned) pinnedCount += 1
    if (pool[i].tierIncluded) tierCount += 1
    catCounts[pool[i].category] = (catCounts[pool[i].category] || 0) + 1
  }
  var recentCount = buildRecentEntries(pool, state, false).length

  var views = [
    { id: "all", label: "All Services", count: pool.length, section: "view" },
    { id: "pinned", label: "Pinned", count: pinnedCount, section: "view" }
  ]
  if (plan !== "standard") {
    views.push({ id: "tier", label: info.viewLabel, count: tierCount, section: "view" })
  }
  views.push({ id: "recent", label: "Recent", count: recentCount, section: "view" })

  var categories = (catalog && catalog.categories) || []
  for (var j = 0; j < categories.length; j++) {
    var cat = categories[j]
    views.push({
      id: cat.id,
      label: categoryLabelForPlan(cat, plan),
      count: catCounts[cat.id] || 0,
      section: "category"
    })
  }
  return views
}

function viewTitle(catalog, state, activeView) {
  var plan = normalizePlan(state ? state.plan : "standard")
  if (activeView === "all") return "All Services"
  if (activeView === "pinned") return "Pinned"
  if (activeView === "tier") return plan !== "standard" ? planInfo(plan).viewLabel : "All Services"
  if (activeView === "recent") return "Recent"
  var cat = catalog && catalog.categoryMap ? catalog.categoryMap[activeView] : null
  return cat ? categoryLabelForPlan(cat, plan) : "All Services"
}

function counts(catalog, state, installedBins) {
  var pool = activeServices(catalog, state, installedBins)
  var tier = 0
  var pinned = 0
  for (var i = 0; i < pool.length; i++) {
    if (pool[i].tierIncluded) tier += 1
    if (pool[i].pinned) pinned += 1
  }
  var hidden = (state && Array.isArray(state.hidden)) ? state.hidden.length : 0
  return {
    total: pool.length,
    tier: tier,
    pinned: pinned,
    hidden: hidden
  }
}

function queryServices(catalog, state, activeView, query, tierOnly, installedBins) {
  var plan = normalizePlan(state ? state.plan : "standard")
  var pool = activeServices(catalog, state, installedBins)
  var trimmed = clampStr(query, 160)
  var effectiveTierOnly = plan !== "standard" && (!!tierOnly || activeView === "tier")
  var onlyPinned = activeView === "pinned"
  var onlyRecent = activeView === "recent"
  var categoryFilter = (activeView !== "all" && activeView !== "pinned" && activeView !== "tier" && activeView !== "recent")
    ? activeView : ""

  if (onlyRecent) {
    var recents = buildRecentEntries(pool, state, effectiveTierOnly)
    var outRecent = []
    for (var r = 0; r < recents.length; r++) {
      if (matchesQuery(recents[r], trimmed)) outRecent.push(recents[r])
    }
    return outRecent
  }

  var matches = []
  for (var i = 0; i < pool.length; i++) {
    var entry = pool[i]
    if (effectiveTierOnly && !entry.tierIncluded) continue
    if (onlyPinned && !entry.pinned) continue
    if (categoryFilter && entry.category !== categoryFilter) continue
    if (!matchesQuery(entry, trimmed)) continue
    matches.push(entry)
  }

  if (trimmed.length > 0) {
    matches.sort(function(a, b) {
      var sa = matchScore(a, trimmed)
      var sb = matchScore(b, trimmed)
      if (sa !== sb) return sb - sa
      if (a.pinned !== b.pinned) return a.pinned ? -1 : 1
      return a.catalogOrder - b.catalogOrder
    })
  } else if (onlyPinned) {
    matches.sort(function(a, b) { return a.pinOrder - b.pinOrder })
  } else {
    matches.sort(function(a, b) { return a.catalogOrder - b.catalogOrder })
  }

  return matches
}

function withSetPlan(state, planId) {
  var next = cloneState(state)
  next.plan = normalizePlan(planId)
  return next
}

function withRecordedRecent(state, id) {
  var next = cloneState(state)
  var nextRecent = [id]
  for (var i = 0; i < next.recent.length && nextRecent.length < MAX_RECENT; i++) {
    if (next.recent[i] !== id) nextRecent.push(next.recent[i])
  }
  next.recent = nextRecent
  return next
}

function withToggledPin(state, id) {
  var next = cloneState(state)
  var idx = next.pinned.indexOf(id)
  var nowPinned = false
  if (idx >= 0) {
    next.pinned.splice(idx, 1)
    nowPinned = false
  } else {
    next.pinned.push(id)
    nowPinned = true
  }
  return { nowPinned: nowPinned, state: next }
}

function withSetLaunchMode(state, openAsWebApp) {
  var next = cloneState(state)
  next.openAsWebApp = !!openAsWebApp
  return next
}

function withRemovedOrHidden(catalog, state, id) {
  var next = cloneState(state)
  var isCustom = false
  var nextCustom = []
  for (var i = 0; i < next.custom.length; i++) {
    if (next.custom[i].id === id) {
      isCustom = true
    } else {
      nextCustom.push(next.custom[i])
    }
  }
  next.custom = nextCustom

  if (!isCustom) {
    if (next.hidden.indexOf(id) === -1) next.hidden.push(id)
  }
  var pIdx = next.pinned.indexOf(id)
  if (pIdx >= 0) next.pinned.splice(pIdx, 1)
  var rIdx = next.recent.indexOf(id)
  if (rIdx >= 0) next.recent.splice(rIdx, 1)

  return { removedCustom: isCustom, state: next }
}

function withRestoredHidden(state) {
  var next = cloneState(state)
  var count = next.hidden.length
  next.hidden = []
  return { count: count, state: next }
}

function withAddedCustom(catalog, state, name, target, category, description, kind, planPerk, planNote) {
  var cleanName = clampStr(name, 120)
  var cleanKind = (kind === "local" || kind === "terminal") ? kind : "web"
  var cleanTarget = clampStr(target, 2048)
  if (!cleanName) return { ok: false, error: "Service name is required." }
  if (!cleanTarget) return { ok: false, error: cleanKind === "web" ? "URL is required." : "Command is required." }

  if (cleanKind === "web" && !/^https?:\/\//i.test(cleanTarget)) {
    if (/^[a-zA-Z][a-zA-Z0-9+.-]*:/.test(cleanTarget)) {
      return { ok: false, error: "Only http:// and https:// URLs are allowed." }
    }
    cleanTarget = "https://" + cleanTarget
  }
  if (!isSafeTarget(cleanKind, cleanTarget)) {
    return { ok: false, error: cleanKind === "web" ? "Enter a valid http:// or https:// URL." : "Enter a valid executable name or path." }
  }

  var catMap = (catalog && catalog.categoryMap) || ({})
  var cleanCat = catMap[category] ? category : "workspace"

  var existing = ({})
  var builtins = (catalog && catalog.services) || []
  for (var i = 0; i < builtins.length; i++) existing[builtins[i].id] = true
  var curCustom = (state && state.custom) || []
  for (var j = 0; j < curCustom.length; j++) existing[curCustom[j].id] = true

  var baseId = "custom-" + slugifyId(cleanName)
  var id = baseId
  var n = 2
  while (existing[id]) {
    id = baseId + "-" + n
    n += 1
  }

  var next = cloneState(state)
  if (next.custom.length >= MAX_CUSTOM) {
    return { ok: false, error: "Custom service limit reached." }
  }

  next.custom.push({
    id: id,
    name: cleanName,
    description: clampStr(description, 240),
    category: cleanCat,
    categoryLabel: catMap[cleanCat] ? catMap[cleanCat].label : cleanCat,
    kind: cleanKind,
    target: cleanTarget,
    displayTarget: displayTarget(cleanKind, cleanTarget),
    badge: badgeFromName(cleanName),
    color: categoryFallbackColor(cleanCat),
    plans: planPerk ? ["one", "pro", "ultra"] : [],
    planPerk: !!planPerk,
    planNote: planPerk ? clampStr(planNote, 64) : "",
    keywords: [],
    defaultPinned: false,
    custom: true
  })

  return { ok: true, id: id, name: cleanName, state: next }
}
