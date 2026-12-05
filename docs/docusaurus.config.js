const repository = 'https://github.com/anasyd/react-native-pcm-player-lite';

module.exports = {
  title: 'PCM Player Lite',
  tagline: 'Stream raw PCM audio in React Native',
  url: 'https://anasyd.github.io',
  baseUrl: '/react-native-pcm-player-lite/',
  onBrokenLinks: 'throw',
  onBrokenAnchors: 'throw',
  markdown: {
    hooks: {onBrokenMarkdownLinks: 'throw'},
  },
  presets: [
    [
      'classic',
      {
        docs: {path: 'content', routeBasePath: '/', sidebarPath: './sidebars.js'},
        blog: false,
      },
    ],
  ],
  themeConfig: {
    navbar: {
      title: 'PCM Player Lite',
      items: [
        {type: 'docSidebar', sidebarId: 'guide', label: 'Docs', position: 'left'},
        {href: repository, label: 'GitHub', position: 'right'},
      ],
    },
  },
};
