@file:OptIn(ExperimentalMaterial3Api::class)

package app.oneglove.android

import android.Manifest
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.outlined.Home
import androidx.compose.material.icons.outlined.Map
import androidx.compose.material.icons.outlined.Search
import androidx.compose.material.icons.outlined.WavingHand
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ExtendedFloatingActionButton
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.launch

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge(SystemBarStyle.dark(0), SystemBarStyle.dark(0))
        Session.init(applicationContext)
        setContent { MaterialTheme(colorScheme = OneGloveColors) { Root() } }
    }
}

private const val HOME = 0
private const val MAP = 1
private const val GLOVES = 2
private const val LOST = 3

@Composable
fun Root() {
    val ctx = LocalContext.current
    var tab by rememberSaveable { mutableIntStateOf(HOME) }
    var selected by remember { mutableStateOf<Sighting?>(null) }   // detail page
    var posting by remember { mutableStateOf<String?>(null) }      // "found" or "lost" (APB) flow
    val askLocation = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { Loc.request(ctx) }

    LaunchedEffect(Unit) {
        askLocation.launch(arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION))
        launch { Session.watchAuth() }
        Wall.load()
    }

    Box(Modifier.fillMaxSize().background(Black)) {
        Scaffold(
            containerColor = Black, contentColor = Cream,
            bottomBar = {
                NavigationBar(containerColor = Black) {
                    listOf("Home" to Icons.Outlined.Home, "Map" to Icons.Outlined.Map, "Gloves" to Icons.Outlined.WavingHand, "Lost?" to Icons.Outlined.Search).forEachIndexed { i, (label, icon) ->
                        NavigationBarItem(
                            selected = tab == i, onClick = { tab = i },
                            icon = { Icon(icon, null) }, label = { Text(label, style = body(11, FontWeight.Medium)) },
                            colors = NavigationBarItemDefaults.colors(selectedIconColor = Black, selectedTextColor = Gold, indicatorColor = Gold, unselectedIconColor = CreamDim, unselectedTextColor = CreamDim),
                        )
                    }
                }
            },
            floatingActionButton = {
                if (tab != LOST) ExtendedFloatingActionButton(
                    onClick = { posting = "found" }, containerColor = Gold, contentColor = Black, shape = RoundedCornerShape(50),
                    icon = { Icon(Icons.Filled.Add, null) }, text = { Text("FOUND A GLOVE", style = display(20, 1.0)) },
                )
            },
        ) { pad ->
            Box(Modifier.padding(pad)) {
                when (tab) {
                    HOME -> HomeScreen({ tab = it }, { posting = "found" }, { selected = it })
                    MAP -> MapScreen { selected = it }
                    GLOVES -> CommunityScreen { selected = it }
                    else -> LostScreen({ selected = it }, { posting = "lost" })
                }
            }
        }
        selected?.let { s -> DetailPage(s, onClose = { selected = null }, onSeenIt = { posting = "found" }) }
        posting?.let { kind -> FoundFlow(kind) { posting = null } }
    }
}

// MARK: - Home

@Composable
fun HomeScreen(goTab: (Int) -> Unit, onFound: () -> Unit, onSelect: (Sighting) -> Unit) {
    val scope = rememberCoroutineScope()
    PullToRefreshBox(Wall.loading, { scope.launch { Wall.load() } }) {
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp).padding(bottom = 80.dp), verticalArrangement = Arrangement.spacedBy(24.dp)) {
            // hero
            Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    GloveMark(44.dp)
                    Text("ONE GLOVE", color = Gold, style = display(40, 3.0))
                }
                Text("LET'S GET TOGETHER AND REUNITE", Modifier.fillMaxWidth(), color = Gold, style = display(20, 3.0), textAlign = TextAlign.Center)
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    BigButton("FOUND A GLOVE?", "Photograph it where it lies", Green, Modifier.weight(1f), onFound)
                    BigButton("LOST A GLOVE?", "Find it here", Red, Modifier.weight(1f)) { goTab(LOST) }
                }
            }
            Wall.gloveOfDay?.let { god ->
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    SectionHeader("Glove of the day", "All gloves") { goTab(GLOVES) }
                    Column(Modifier.clip(RoundedCornerShape(16.dp)).background(Card).clickable { onSelect(god) }) {
                        SightingPhoto(god, Modifier.fillMaxWidth().height(240.dp))
                        Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                            Text(god.caption, color = Cream, style = body(17, FontWeight.SemiBold))
                            Text("${god.placeLine} · ${ago(god.foundAtMillis)}", color = CreamDim, style = body(13))
                            Text("SPONSOR SLOT AVAILABLE", color = Gold, style = body(10, FontWeight.SemiBold, 1.5))
                        }
                    }
                }
            }
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                SectionHeader("Latest sightings", "See all") { goTab(GLOVES) }
                LazyRow(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    items(Wall.sightings.take(8), key = { it.id }) { s -> SightingCard(s, Modifier.width(170.dp)) { onSelect(s) } }
                }
            }
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                SectionHeader("The world", "Open map") { goTab(MAP) }
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Stat(Wall.stats.sightings, "Gloves", Modifier.weight(1f))
                    Stat(Wall.stats.countries, "Countries", Modifier.weight(1f))
                    Stat(Wall.stats.reunited, "Reunited", Modifier.weight(1f))
                }
            }
            Wall.error?.let { Text(it, color = Red, style = body(13)) }
            AboutFooter()
        }
    }
}

@Composable
private fun BigButton(title: String, sub: String, color: Color, modifier: Modifier, onClick: () -> Unit) {
    Column(modifier.clip(RoundedCornerShape(16.dp)).background(color).clickable(onClick = onClick).padding(vertical = 18.dp, horizontal = 8.dp),
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Text(title, color = Color.White, style = display(26, 1.0), textAlign = TextAlign.Center)
        Text(sub, color = Color.White.copy(alpha = 0.9f), style = body(12), textAlign = TextAlign.Center)
    }
}

@Composable
private fun Stat(n: Int, label: String, modifier: Modifier) {
    Column(modifier.clip(RoundedCornerShape(12.dp)).background(Card).padding(vertical = 12.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        Text("$n", color = Gold, style = display(34))
        Text(label.uppercase(), color = CreamDim, style = body(10, FontWeight.SemiBold, 1.5))
    }
}

/** Legal links, plus sign-out and account deletion once someone has signed in to claim a glove. */
@Composable
private fun AboutFooter() {
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    var confirmDelete by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(18.dp)) {
            listOf("Terms" to "terms.html", "Privacy" to "privacy.html", "Support" to "support.html").forEach { (label, page) ->
                Text(label, Modifier.clickable { openUrl(ctx, SITE + page) }, color = CreamDim, style = body(13))
            }
        }
        if (Session.userId != null) Row(horizontalArrangement = Arrangement.spacedBy(18.dp)) {
            Text("Sign out", Modifier.clickable { scope.launch { Session.signOut() } }, color = CreamDim, style = body(13))
            Text("Delete account", Modifier.clickable { confirmDelete = true }, color = Red, style = body(13))
        }
        error?.let { Text(it, color = Red, style = body(13)) }
    }
    if (confirmDelete) AlertDialog(
        onDismissRequest = { confirmDelete = false },
        title = { Text("Delete your account?") },
        text = { Text("This removes your sign-in, profile, claims and messages for good. Gloves you posted stay on the map with no link to you.") },
        confirmButton = {
            TextButton({
                confirmDelete = false
                scope.launch { try { Session.deleteAccount() } catch (e: Exception) { error = "Couldn't delete: ${e.message}" } }
            }) { Text("Delete", color = Red) }
        },
        dismissButton = { TextButton({ confirmDelete = false }) { Text("Cancel") } },
    )
}
