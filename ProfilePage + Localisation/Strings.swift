//
//  Strings.swift
//  HKventure
//

import Foundation

// Single Language definition used app-wide (no separate file).
enum Language: String, CaseIterable, Identifiable, Codable, Hashable {
    case en, zh, es, fr, de
    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .en: return "English"
        case .zh: return "繁體中文"
        case .es: return "Español"
        case .fr: return "Français"
        case .de: return "Deutsch"
        }
    }
}

// Global localization table used by LocalizationService.
struct Strings {
    static let localized: [String: [Language: String]] = [
        // App sections
        "home.title": [.en: "Home", .zh: "主頁", .es: "Inicio", .fr: "Accueil", .de: "Start"],
        "chat.title": [.en: "Chat", .zh: "聊天", .es: "Chat", .fr: "Discussion", .de: "Chat"],
        "planner.title": [.en: "Planner", .zh: "行程", .es: "Planificador", .fr: "Planificateur", .de: "Planer"],
        "community.title": [.en: "Community", .zh: "社群", .es: "Comunidad", .fr: "Communauté", .de: "Gemeinschaft"],
        "profile.title": [.en: "Profile", .zh: "個人", .es: "Perfil", .fr: "Profil", .de: "Profil"],

        // Common labels
        "transport": [.en: "Transport", .zh: "交通", .es: "Transporte", .fr: "Transport", .de: "Verkehr"],
        "reviews": [.en: "Reviews", .zh: "評價", .es: "Reseñas", .fr: "Avis", .de: "Bewertungen"],
        "create.trip": [.en: "Create Trip", .zh: "建立行程", .es: "Crear viaje", .fr: "Créer un voyage", .de: "Reise erstellen"],
        "add.to.trip": [.en: "Add to Trip", .zh: "加入行程", .es: "Añadir al viaje", .fr: "Ajouter au voyage", .de: "Zur Reise hinzufügen"],
        "add.to.planner": [.en: "Add to Planner", .zh: "加入行程表", .es: "Añadir al plan", .fr: "Ajouter au planning", .de: "Zum Planer hinzufügen"],
        "open.in.maps": [.en: "Open in Maps", .zh: "在地圖中開啟", .es: "Abrir en Mapas", .fr: "Ouvrir dans Plans", .de: "In Karten öffnen"],

        // Categories
        "category.landmark": [.en: "Landmark", .zh: "地標", .es: "Emblema", .fr: "Monument", .de: "Sehenswürdigkeit"],
        "category.food": [.en: "Food", .zh: "美食", .es: "Comida", .fr: "Gastronomie", .de: "Essen"],
        "category.culture": [.en: "Culture", .zh: "文化", .es: "Cultura", .fr: "Culture", .de: "Kultur"],
        "category.shopping": [.en: "Shopping", .zh: "購物", .es: "Compras", .fr: "Shopping", .de: "Shopping"],

        // Time picker / planner
        "schedule.header": [.en: "Schedule", .zh: "行程安排", .es: "Horario", .fr: "Programme", .de: "Zeitplan"],
        "schedule.date": [.en: "Date", .zh: "日期", .es: "Fecha", .fr: "Date", .de: "Datum"],
        "schedule.start": [.en: "Start time", .zh: "開始時間", .es: "Hora de inicio", .fr: "Heure de début", .de: "Beginn"],
        "schedule.end": [.en: "End time", .zh: "結束時間", .es: "Hora de fin", .fr: "Heure de fin", .de: "Ende"],
        "timepicker.title": [.en: "Pick the time", .zh: "選擇時間", .es: "Elige la hora", .fr: "Choisir l’heure", .de: "Uhrzeit wählen"],
        "planner.toggle": [.en: "Add to planner", .zh: "加入行程表", .es: "Añadir al plan", .fr: "Ajouter au planning", .de: "Zum Planer hinzufügen"],
        "planner.start": [.en: "Start time", .zh: "開始時間", .es: "Hora de inicio", .fr: "Heure de début", .de: "Beginn"],
        "planner.end": [.en: "End time", .zh: "結束時間", .es: "Hora de fin", .fr: "Heure de fin", .de: "Ende"],
        "planner.use.trip.times": [.en: "Use trip times", .zh: "使用行程時間", .es: "Usar horas del viaje", .fr: "Utiliser les heures du voyage", .de: "Reisezeiten übernehmen"],

        // Common actions
        "common.cancel": [.en: "Cancel", .zh: "取消", .es: "Cancelar", .fr: "Annuler", .de: "Abbrechen"],
        "common.confirm": [.en: "Confirm", .zh: "確認", .es: "Confirmar", .fr: "Confirmer", .de: "Bestätigen"],

        // Empty states
        "reviews.empty": [.en: "No user reviews yet", .zh: "尚無用戶評價", .es: "Sin reseñas aún", .fr: "Aucun avis pour le moment", .de: "Noch keine Bewertungen"],
        "reviews.empty.desc": [.en: "Be the first to leave a comment.", .zh: "成為第一位留言的用戶。", .es: "Sé el primero en comentar.", .fr: "Soyez le premier à laisser un commentaire.", .de: "Seien Sie der Erste, der kommentiert."],
        "comment.placeholder": [.en: "Add a comment…", .zh: "新增留言…", .es: "Añadir comentario…", .fr: "Ajouter un commentaire…", .de: "Kommentar hinzufügen…"],
        "location.unavailable": [.en: "Location unavailable", .zh: "無可用位置", .es: "Ubicación no disponible", .fr: "Localisation indisponible", .de: "Standort nicht verfügbar"],
        "location.unavailable.desc": [.en: "This attraction has no coordinates.", .zh: "此景點沒有座標資訊。", .es: "Esta atracción no tiene coordenadas.", .fr: "Cette attraction n’a pas de coordonnées.", .de: "Diese Attraktion hat keine Koordinaten."],

        // Added keys used by HomePage
        "Search": [.en: "Search", .zh: "搜尋", .es: "Buscar", .fr: "Rechercher", .de: "Suchen"],
        "Clear search": [.en: "Clear search", .zh: "清除搜尋", .es: "Borrar búsqueda", .fr: "Effacer la recherche", .de: "Suche löschen"],
        "All": [.en: "All", .zh: "全部", .es: "Todo", .fr: "Tous", .de: "Alle"],
        "Sort": [.en: "Sort", .zh: "排序", .es: "Ordenar", .fr: "Trier", .de: "Sortieren"],
        "Rating": [.en: "Rating", .zh: "評分", .es: "Valoración", .fr: "Note", .de: "Bewertung"],
        "Name": [.en: "Name", .zh: "名稱", .es: "Nombre", .fr: "Nom", .de: "Name"],
        "results": [.en: "results", .zh: "個結果", .es: "resultados", .fr: "résultats", .de: "Ergebnisse"],
        "Reset filters": [.en: "Reset filters", .zh: "重設篩選", .es: "Restablecer filtros", .fr: "Réinitialiser les filtres", .de: "Filter zurücksetzen"],
        "No attraction found": [.en: "No attraction found", .zh: "找不到景點", .es: "No se encontraron atracciones", .fr: "Aucune attraction trouvée", .de: "Keine Sehenswürdigkeit gefunden"],
        "try different search": [.en: "Try a different search or category.", .zh: "嘗試不同的搜尋或分類。", .es: "Prueba otra búsqueda o categoría.", .fr: "Essayez une autre recherche ou catégorie.", .de: "Versuchen Sie eine andere Suche oder Kategorie."],
        "Clear category": [.en: "Clear category", .zh: "清除分類", .es: "Borrar categoría", .fr: "Effacer la catégorie", .de: "Kategorie löschen"],
        "Featured": [.en: "Featured", .zh: "精選", .es: "Destacado", .fr: "À la une", .de: "Empfohlen"],
        "Home": [.en: "Home", .zh: "主頁", .es: "Inicio", .fr: "Accueil", .de: "Start"],

        // Added keys used by CommunityPage
        "community.empty": [.en: "No community posts yet", .zh: "尚無社群貼文", .es: "Aún no hay publicaciones", .fr: "Aucune publication pour le moment", .de: "Noch keine Community-Beiträge"],
        "community.empty.desc": [.en: "Come back later or create your first plan!", .zh: "稍後再來或建立你的第一個行程！", .es: "Vuelve más tarde o crea tu primer plan.", .fr: "Revenez plus tard ou créez votre premier plan !", .de: "Kommen Sie später wieder oder erstellen Sie Ihren ersten Plan!"],
        "You": [.en: "You", .zh: "你", .es: "Tú", .fr: "Vous", .de: "Du"],
        "Copied": [.en: "Copied", .zh: "已複製", .es: "Copiado", .fr: "Copié", .de: "Kopiert"],
        "Copy": [.en: "Copy", .zh: "複製", .es: "Copiar", .fr: "Copier", .de: "Kopieren"],
        "Details": [.en: "Details", .zh: "詳情", .es: "Detalles", .fr: "Détails", .de: "Details"],
        "community.plan.by": [.en: "Plan by", .zh: "計畫者", .es: "Plan por", .fr: "Plan par", .de: "Plan von"],
        "community.plan.section": [.en: "Plan", .zh: "行程", .es: "Plan", .fr: "Plan", .de: "Plan"],

        // Category names for UI chips via LocalizationService.t
        "Landmark": [.en: "Landmark", .zh: "地標", .es: "Emblema", .fr: "Monument", .de: "Sehenswürdigkeit"],
        "Food": [.en: "Food", .zh: "美食", .es: "Comida", .fr: "Gastronomie", .de: "Essen"],
        "Culture": [.en: "Culture", .zh: "文化", .es: "Cultura", .fr: "Culture", .de: "Kultur"],
        "Shopping": [.en: "Shopping", .zh: "購物", .es: "Compras", .fr: "Shopping", .de: "Shopping"]
    ]
}

// Simple localization helper
enum LocalizationService {
    static func t(_ key: String, _ lang: Language) -> String {
        if let v = Strings.localized[key]?[lang] { return v }
        if let en = Strings.localized[key]?[.en] { return en }
        return key
    }

    static func tf(_ key: String, _ lang: Language, _ args: CVarArg...) -> String {
        let base = t(key, lang)
        return String(format: base, locale: locale(for: lang), arguments: args)
    }

    private static func locale(for lang: Language) -> Locale {
        switch lang {
        case .en: return Locale(identifier: "en")
        case .zh: return Locale(identifier: "zh-Hant")
        case .es: return Locale(identifier: "es")
        case .fr: return Locale(identifier: "fr")
        case .de: return Locale(identifier: "de")
        }
    }
}

// Shared multilingual string used in models.
// Optional fields + robust fallback to first non-empty.
struct LocalizedString: Codable, Hashable {
    var en: String
    var zh: String?
    var es: String?
    var fr: String?
    var de: String?

    init(en: String = "", zh: String? = nil, es: String? = nil, fr: String? = nil, de: String? = nil) {
        self.en = en
        self.zh = zh
        self.es = es
        self.fr = fr
        self.de = de
    }

    func text(for lang: Language) -> String {
        switch lang {
        case .en: return fallback(en, zh, es, fr, de)
        case .zh: return fallback(zh, en, es, fr, de)
        case .es: return fallback(es, en, zh, fr, de)
        case .fr: return fallback(fr, en, zh, es, de)
        case .de: return fallback(de, en, zh, es, fr)
        }
    }

    private func fallback(_ a: String?, _ b: String?, _ c: String?, _ d: String?, _ e: String?) -> String {
        for s in [a, b, c, d, e] {
            if let v = s?.trimmingCharacters(in: .whitespacesAndNewlines), !v.isEmpty { return v }
        }
        return ""
    }
}
