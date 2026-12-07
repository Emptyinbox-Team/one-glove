package app.oneglove.android

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class ModelsTest {
    @Test fun flagFromIsoCode() {
        assertEquals("🇨🇦", flag("CA"))
        assertEquals("🇳🇿", flag("nz"))
        assertEquals("", flag(""))
    }

    @Test fun demoIndexFromPhotoPath() {
        assertEquals(19, demoIndex("demo/demo-19.svg"))
        assertEquals(2, demoIndex("demo/demo-02.svg"))
        assertNull(demoIndex("app/3f2a.jpg"))
    }

    @Test fun distanceLabel() {
        assertEquals("950 m", km(950))
        assertEquals("1.5 km", km(1500))
    }

    @Test fun photoScalesDownNeverUp() {
        assertEquals(1600 to 1200, scaledSize(4000, 3000, 1600))
        assertEquals(900 to 1600, scaledSize(2250, 4000, 1600))
        assertEquals(800 to 600, scaledSize(800, 600, 1600))
    }

    @Test fun decodesWallRow() {   // a real og_wall row, with a null caption and an unknown column thrown in
        val row = """{"id":"e4370a81-a127-4cdb-9ec4-3fe3c4367ad1","kind":"found","photo_path":"demo/demo-19.svg","caption":null,"glove_type":"work","colours":["yellow"],
            "lat":50.319,"lng":-122.801,"place":"Pemberton Meadows Rd","city":"Pemberton","country":"CA","found_at":"2026-12-06T15:47:16.251407+00:00","status":"live","source":"app",
            "instagram_url":null,"instagram_handle":null,"likes_count":65,"is_glove_of_day":null,"reward":null,"created_at":"2026-12-06T21:47:16.251407+00:00","poster":"abc"}"""
        val s = json.decodeFromString<Sighting>(row)
        assertEquals("", s.caption)
        assertEquals(19, s.demoIndex)
        assertEquals("Pemberton Meadows Rd · Pemberton · \uD83C\uDDE8\uD83C\uDDE6", s.placeLine)
        assertEquals(1796572036251L, s.foundAtMillis)
        assertNull(s.distanceM)
    }

    @Test fun shareTextMatchesIos() {
        val s = Sighting(id = "ABCDEF12-0000-0000-0000-000000000000", photoPath = "demo/demo-01.svg", caption = "Still here.", lat = 0.0, lng = 0.0, foundAt = "2026-12-06T15:47:16.251407+00:00")
        assertEquals("Still here. #OneGlove @oneglove https://emptyinbox-team.github.io/one-glove/app/#/g/abcdef12-0000-0000-0000-000000000000", shareText(s))
        assertEquals("APB: Still here. #OneGlove @oneglove ${s.shareUrl}", shareText(s.copy(kind = "lost")))
    }
}
