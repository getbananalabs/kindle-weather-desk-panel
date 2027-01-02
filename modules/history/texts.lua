return {
  en = {
    name = "This day in history", tab = "History", -- in the settings, on the button
    title = function(date) return date, "in history" end, -- bold part, light part
    subtitle = "What happened on this day",
    source = "Based on Wikipedia, CC BY-SA 4.0",
  },

  cs = {
    name = "Tento den v historii", tab = "Historie", -- in the settings, on the button
    title = function(date) return date, "v historii" end, -- bold part, light part
    subtitle = "Co se stalo v tento den",
    source = "Podle české Wikipedie, CC BY-SA 4.0",
  },
}
