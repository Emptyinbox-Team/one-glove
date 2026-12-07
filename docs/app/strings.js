// All user-facing copy. Add a language by adding a key and switching window.OG_LANG.
window.OG_STRINGS = { en: {
  tagline: "Let's get together and reunite",
  found_q: "FOUND A GLOVE?", found_sub: "Photograph it where it lies",
  lost_q: "LOST A GLOVE?", lost_sub: "Find it here",
  god: "Glove of the Day", latest: "Latest sightings", explore: "Explore the world map", gloves_on_map: "gloves on the map",
  caption_ideas: [
    "Left behind. Waiting for my other half.", "Last seen enjoying après-ski.", "One glove. No plans. Just chilling.",
    "Relationship status: it's complicated.", "Currently looking for a new owner.", "Abandoned on the slopes. Send help.",
    "Living its best single life.", "Has seen things. Won't say what.", "Waving at strangers since this morning.",
    "Lost its better half. Open to offers.", "Five fingers, zero plans.", "Still here. Still fabulous."
  ],
  apb_ideas: [
    "Lost its partner. Reward: my undying gratitude.", "One glove at home, crying. Have you seen its twin?", "Missing: right hand. Last seen living its best life.",
    "Lost on the mountain. The left one refuses to go out alone.", "Dropped somewhere between hot chocolate and the gondola.", "If found, please return. It has a family."
  ],
  types: { glove: "Glove", mitten: "Mitten", ski: "Ski glove", leather: "Leather", knit: "Knitted", work: "Work glove", kids: "Kids'", other: "Other" },
  colours: ["black","brown","tan","grey","white","navy","blue","red","orange","pink","green","yellow","purple"],
  when: { today: "Today", yesterday: "Yesterday", week: "This week", month: "This month", range: "Pick dates" }
}};
window.OG_LANG = "en";
window.t = (k) => window.OG_STRINGS[window.OG_LANG][k];
