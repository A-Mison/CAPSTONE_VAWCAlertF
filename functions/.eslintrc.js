// functions/.eslintrc.js
module.exports = {
  root: true,
  env: {
    es6: true,
    node: true,
  },
  parser: "@typescript-eslint/parser",
  parserOptions: {
    project: ["tsconfig.json", "tsconfig.dev.json"],
    sourceType: "module",
  },
  ignorePatterns: [
    "/lib/**/*",
    "/dist/**/*",
  ],
  plugins: ["@typescript-eslint"],
  extends: [
    "eslint:recommended",
    "plugin:@typescript-eslint/recommended",
  ],
  rules: {
    // 🔥 Relax the rules that are breaking your deploy
    "linebreak-style": "off",                 // allow CRLF on Windows
    "max-len": "off",                         // no 80-char limit
    "quotes": "off",                          // allow single or double quotes
    "@typescript-eslint/no-explicit-any": "off",
  },
};
