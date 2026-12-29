/** @type {import('tailwindcss').Config} */
module.exports = {
  content: [
    "./app/**/*.{rb,erb,haml,slim}",
    "./lib/**/*.rb",
    "./plugins/**/*.{rb,erb}",
    "./config/**/*.{rb,yml}",
  ],
  theme: {
    extend: {},
  },
  plugins: [require("daisyui")],
  daisyui: {
    themes: ["dark", "light", "night", "dracula", "coffee"],
    darkTheme: "dark",
  },
};
