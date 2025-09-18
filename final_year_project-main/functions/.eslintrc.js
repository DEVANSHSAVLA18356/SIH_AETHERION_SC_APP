module.exports = {
  env: {
    es2021: true,
    node: true,
  },
  extends: ['google'],
  parserOptions: {
    ecmaVersion: 12,
    sourceType: 'module',
  },
  rules: {
    'max-len': ['error', {code: 120}],
    'no-unused-vars': 'warn',
    'no-console': 'off',
  },
};
