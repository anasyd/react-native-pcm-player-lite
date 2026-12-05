const path = require('node:path');
const { getDefaultConfig } = require('expo/metro-config');

const config = getDefaultConfig(__dirname);

// The file: dependency is an npm symlink to the package under development.
config.watchFolders.push(path.resolve(__dirname, '../..'));
config.resolver.nodeModulesPaths.push(path.join(__dirname, 'node_modules'));

module.exports = config;
