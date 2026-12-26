/// The songs of the game (files in assets/audio). A further calm song for play: put the file there and add its line to
/// [calmSongs].
library;

const menuSong = 'audio/menu.mp3';
const calmSongs = [
  'audio/calm_1.mp3',
  'audio/calm_2.mp3',
  'audio/calm_3.mp3',
];
const battleSong = 'audio/battle.mp3';

/// What the music goes with: the menus, a game, or a great battle of the campaign.
enum MusicScene { menu, calm, battle }
