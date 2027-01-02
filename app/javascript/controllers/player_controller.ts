import {Controller} from "@hotwired/stimulus"
import {IsSlugFavourited} from "../db"
import {Howl, Howler} from 'howler'
import {Playlist, Track} from "../interfaces"

Howler.autoSuspend = false;

const FULLSCREEN_PLAYER_STATE = 'fullscreenPlayerOpen';

export default class PlayerController extends Controller<HTMLElement> {
  static targets = [
    "container", "fullscreenPlayer", "closeButton", "backdrop", "thumbnail", "trackTitle", "trackSubtitle", "trackCount",
    "recordingLink", "currentTime", "duration", "progress", "volumeControl", "isPlaying"
  ];

  declare readonly containerTarget: HTMLElement;
  declare readonly fullscreenPlayerTarget: HTMLElement;
  declare readonly closeButtonTarget: HTMLButtonElement;
  declare readonly backdropTarget: HTMLImageElement;
  declare readonly thumbnailTargets: HTMLImageElement[];
  declare readonly trackTitleTargets: HTMLElement[];
  declare readonly trackSubtitleTargets: HTMLElement[];
  declare readonly trackCountTargets: HTMLElement[];
  declare readonly recordingLinkTargets: HTMLAnchorElement[];
  declare readonly currentTimeTargets: HTMLElement[];
  declare readonly durationTargets: HTMLElement[];
  declare readonly progressTargets: (HTMLProgressElement | HTMLInputElement)[];
  declare readonly volumeControlTargets: HTMLInputElement[];
  declare readonly isPlayingTargets: HTMLInputElement[];

  declare readonly hasContainerTarget: boolean;
  declare readonly hasFullscreenPlayerTarget: boolean;
  declare readonly hasCloseButtonTarget: boolean;
  declare readonly hasBackdropTarget: boolean;

  isPlaying = false;
  isMuted = false;
  isScrubbing = false;
  fullscreenPlayerOpener: HTMLElement | null = null;
  fullscreenPlayerUrl: string | null = null;

  mobileBreakpointPx: number;
  iOS: boolean;

  playlist: Playlist | null;

  currentTrackIdx: number | null = null;
  interval: number | null = null; // Used to update timestamp and progress bar

  isEmbedPlayer: boolean;

  defaultSeekOffsetSeconds = 10;

  // Events
  isDesktop() {
    return window.matchMedia(`(min-width: ${this.mobileBreakpointPx}px)`).matches;
  }

  showFullscreenPlayerIfMobile(event: Event) {
    if (this.isDesktop()) return;
    if ((event.target as HTMLElement).closest('button, input')) return;

    this.showFullscreenPlayer();
  }

  showFullscreenPlayer() {
    if (!this.hasFullscreenPlayerTarget) return;

    if (!this.fullscreenPlayerTarget.classList.contains('translate-y-full')) return;

    this.fullscreenPlayerOpener = document.activeElement as HTMLElement | null;
    this.fullscreenPlayerUrl = window.location.href;

    this.fullscreenPlayerTarget.inert = false;
    this.fullscreenPlayerTarget.classList.remove('translate-y-full');

    // Add a history entry, so that the back button closes the fullscreen player
    if (!history.state?.[FULLSCREEN_PLAYER_STATE])
      history.pushState({ ...history.state, [FULLSCREEN_PLAYER_STATE]: true }, '');

    if (this.hasCloseButtonTarget)
      this.closeButtonTarget.focus({ preventScroll: true });
  }

  hideFullscreenPlayer() {
    // Going back closes the fullscreen player, in onPopState
    if (history.state?.[FULLSCREEN_PLAYER_STATE])
      history.back();
    else
      this.closeFullscreenPlayer();
  }

  isFullscreenPlayerOpen() {
    return this.hasFullscreenPlayerTarget && !this.fullscreenPlayerTarget.classList.contains('translate-y-full');
  }

  // Runs before Turbo's own popstate listener, which would otherwise restore the last page
  onPopState(event: PopStateEvent) {
    if (!this.hasFullscreenPlayerTarget) return;

    const isFullscreenPlayerEntry = !!event.state?.[FULLSCREEN_PLAYER_STATE];

    if (isFullscreenPlayerEntry && !this.isFullscreenPlayerOpen()) {
      event.stopImmediatePropagation();

      if (this.playlist) {
        this.showFullscreenPlayer();
      }
      else {
        const { [FULLSCREEN_PLAYER_STATE]: _, ...state } = history.state;
        history.replaceState(state, '');
      }

      return;
    }

    if (!isFullscreenPlayerEntry && this.isFullscreenPlayerOpen()) {
      this.closeFullscreenPlayer();

      if (window.location.href === this.fullscreenPlayerUrl)
        event.stopImmediatePropagation();
    }
  }

  closeFullscreenPlayer() {
    if (!this.hasFullscreenPlayerTarget) return;

    const hadFocus = this.fullscreenPlayerTarget.contains(document.activeElement);

    this.fullscreenPlayerTarget.classList.add('translate-y-full');
    this.fullscreenPlayerTarget.inert = true;

    if (hadFocus && this.fullscreenPlayerOpener?.isConnected) this.fullscreenPlayerOpener.focus({ preventScroll: true });
    this.fullscreenPlayerOpener = null;
  }

  playPlaylist({detail: {playlist, trackIdx}}: { detail: { playlist: Playlist; trackIdx: number } }) {
    if (this.playlist == null || this.playlist.id !== playlist.id) {
      this.resetAll();

      this.playlist = playlist;

      this.element.dataset.id = playlist.id;
      this.element.dataset.slug = this.getCurrentPlaylistSlug();

      if (this.hasContainerTarget) {
        this.containerTarget.classList.remove('invisible');
        this.containerTarget.classList.remove('opacity-0');
      }

      this.setTrackSubtitle([playlist.title, playlist.venue].filter(Boolean).join(' · '));
      this.setImageUrl(playlist.thumbnail);
      this.setPalette(playlist.palette);

      this.updateFavouriteIcon();
    }

    this.playTrack(trackIdx);
  }

  seek(event) {
    if (this.playlist === null || this.currentTrackIdx === null) return;

    const progressBar = event.currentTarget;

    const currentTrack = this.playlist.tracks[this.currentTrackIdx].howl;

    if (currentTrack == null) return;

    const progressWidth = progressBar.clientWidth;
    const mouseX = event.clientX - progressBar.getBoundingClientRect().left;

    const percent = mouseX / progressWidth;

    currentTrack.seek(this.playlist.tracks[this.currentTrackIdx].duration * percent);

    this.updateTrackPosition();
  }

  scrub(event: InputEvent) {
    if (this.playlist === null || this.currentTrackIdx === null) return;

    const range = event.currentTarget as HTMLInputElement;
    const duration = this.playlist.tracks[this.currentTrackIdx].duration;

    this.isScrubbing = true;
    this.setProgressBar(parseInt(range.value) / 10);

    if (duration)
      this.setCurrentTime(this.getFormattedTime(duration * parseInt(range.value) / 1000));
  }

  scrubEnd(event: Event) {
    this.isScrubbing = false;

    if (this.playlist === null || this.currentTrackIdx === null) return;

    const range = event.currentTarget as HTMLInputElement;
    const track = this.playlist.tracks[this.currentTrackIdx];

    this.seekToTime((track.duration ?? track.howl?.duration() ?? 0) * parseInt(range.value) / 1000);
  }

  playPause() {
    if (this.playlist === null || this.currentTrackIdx === null) {
      if (!this.isEmbedPlayer)
        return;

      document.querySelector<HTMLElement>(
        '[data-controller="playlist"]:not(.hidden) .track'
      )?.click();
      return;
    }

    const isPlaying = !this.isPlaying;

    this.setIsPlayingDisplay(isPlaying);

    const currentTrack = this.playlist.tracks[this.currentTrackIdx].howl;

    if (currentTrack == null) return;

    if (isPlaying && !currentTrack.playing()) {
      this.setPlaybackState('buffering');
      currentTrack.play();
    }

    if (!isPlaying && currentTrack.playing())
      currentTrack.pause();
  }

  nextTrack() {
    if (this.currentTrackIdx == this.playlist.tracks.length - 1) return;

    this.playTrack(this.currentTrackIdx + 1);
  }

  previousTrack() {
    if (this.currentTrackIdx == 0) return;

    this.playTrack(this.currentTrackIdx - 1);
  }

  goToCurrentTrackRecording(event?: Event) {
    event?.preventDefault();

    if (this.currentTrackIdx === null) return;

    if (event && !this.isDesktop() && this.hasContainerTarget && this.containerTarget.contains(event.currentTarget as Node)) return;

    const replaceHistory = !!history.state?.[FULLSCREEN_PLAYER_STATE];
    this.closeFullscreenPlayer();

    window.dispatchEvent(new CustomEvent('player:show-recording', { detail: { id: this.playlist.id } }));
    window.Turbo.visit(this.playlist.tracks[this.currentTrackIdx].recordingUrl, replaceHistory ? { action: 'replace' } : {});
  }

  changeVolume(event: InputEvent) {
    const value = parseInt((event.currentTarget as HTMLInputElement).value) / 100;
    this.setVolume(value);
  }

  setVolume(value: number) {
    this.volumeControlTargets.forEach(range => {
      range.value = (value * 100).toString();
      range.style.setProperty('--pct', `${value * 100}%`);
    });

    Howler.volume(value);
  }

  toggleFavourite() {
    const slug = this.getCurrentPlaylistSlug();
    this.dispatch('toggleFavourite', {detail: {slug}});
  }

  toggleMuted() {
    this.setIsMuted(!this.isMuted);
  }

  setIsMuted(isMuted: boolean) {
    this.isMuted = isMuted;
    this.element.dataset.muted = isMuted.toString();

    this.element.querySelectorAll<HTMLButtonElement>('.player-mute').forEach(button => {
      button.setAttribute('aria-pressed', isMuted.toString());
    });

    Howler.mute(isMuted);

    this.volumeControlTargets.forEach(range => {
      range.disabled = isMuted;
    });
  }

  // Internal

  // Called on initial page load only
  initialize() {
    this.mobileBreakpointPx = 1024;
    this.setIsMuted(false);

    window.addEventListener('player:play-pause', () => this.playPause());
    window.addEventListener('popstate', this.onPopState.bind(this), { capture: true });

    if (history.state?.[FULLSCREEN_PLAYER_STATE]) {
      const { [FULLSCREEN_PLAYER_STATE]: _, ...state } = history.state;
      history.replaceState(state, '');
    }

    this.iOS = [
        'iPad Simulator',
        'iPhone Simulator',
        'iPod Simulator',
        'iPad',
        'iPhone',
        'iPod'
      ].includes(navigator.platform)
      // iPad on iOS 13 detection
      || (navigator.userAgent.includes("Mac") && "ontouchend" in document);

    this.isEmbedPlayer = this.element.dataset.isEmbedPlayer?.toLowerCase() === 'true';

    this.resetAll();
    this.setProgressBar(0);

    this.setVolume(1.0);

    if ("mediaSession" in navigator) {
      const setHandler = (action: MediaSessionAction, handler: MediaSessionActionHandler) => {
        try {
          navigator.mediaSession.setActionHandler(action, handler);
        } catch {
          // Action not supported by this browser
        }
      };

      setHandler("play", this.playPause.bind(this));
      setHandler("pause", this.playPause.bind(this));
      setHandler("stop", this.resetAll.bind(this));

      setHandler("seekbackward", (details) => {
        this.seekRelative(-(details.seekOffset ?? this.defaultSeekOffsetSeconds));
      });

      setHandler("seekforward", (details) => {
        this.seekRelative(details.seekOffset ?? this.defaultSeekOffsetSeconds);
      });

      setHandler("seekto", (details) => {
        if (details.seekTime == null) return;
        this.seekToTime(details.seekTime);
      });

      setHandler("previoustrack", this.previousTrack.bind(this));
      setHandler("nexttrack", this.nextTrack.bind(this));
    }
  }

  // Called on all page loads
  connect() {
    this.setCurrentTrackActive();
  }

  resetTrack() {
    this.setProgressBar();

    this.setCurrentTime("0:00");
    this.setDuration("0:00");

    this.setTrackTitle("");
    this.setTrackCount(null);
    this.setRecordingUrl("");

    if (this.playlist && this.currentTrackIdx !== null) {
      const currentTrack = this.playlist.tracks[this.currentTrackIdx].howl;

      if (currentTrack)
        currentTrack.stop();
    }

    this.currentTrackIdx = null;

    this.setIsPlayingDisplay(false);

    this.clearPositionInterval();
  }

  clearPositionInterval() {
    if (this.interval === null) return;

    clearInterval(this.interval);
    this.interval = null;
  }

  getCurrentPlaylistSlug() {
    if (!this.playlist) return null;

    return this.playlist.url
      .split('/').pop()
      .split('?')[0]
      .split('#')[0];
  }

  async updateFavouriteIcon() {
    this.setFavouriteIcon(null);

    if (!this.playlist) return;

    const slug = this.getCurrentPlaylistSlug();
    const isFavourite = await IsSlugFavourited(slug);

    this.setFavouriteIcon(isFavourite);
  }

  setFavouriteIcon(isFavourite: boolean | null) {
    this.element.dataset.favourite = isFavourite === null ? '' : isFavourite.toString();

    this.element.querySelectorAll<HTMLButtonElement>('.player-favourite').forEach(button => {
      button.setAttribute('aria-pressed', (isFavourite === true).toString());
      button.setAttribute('aria-label', isFavourite ? 'Remove from favourites' : 'Add to favourites');
    });
  }

  setIsPlayingDisplay(isPlaying: boolean) {
    this.isPlaying = isPlaying;
    this.element.dataset.playing = isPlaying.toString();

    this.isPlayingTargets.forEach(checkbox => checkbox.checked = isPlaying);

    this.element.querySelectorAll<HTMLButtonElement>('.player-play').forEach(button => {
      button.setAttribute('aria-label', isPlaying ? 'Pause' : 'Play');
    });
  }

  setCurrentTime(time: string) {
    this.currentTimeTargets.forEach(element => element.textContent = time);
  }

  setDuration(time: string) {
    this.durationTargets.forEach(element => element.textContent = time);
  }

  setProgressBar(value: number | null = null) {
    this.element.style.setProperty('--player-progress', `${value ?? 0}%`);

    this.progressTargets.forEach(progress => {
      if (progress instanceof HTMLInputElement) {
        progress.value = Math.round((value ?? 0) * 10).toString();
        progress.style.setProperty('--pct', `${value ?? 0}%`);
      } else if (value === null) {
        progress.removeAttribute("value");
        progress.classList.remove('progress-primary');
      } else {
        progress.setAttribute("value", value.toString());
        progress.classList.add('progress-primary');
      }
    });
  }

  setTrackTitle(title: string) {
    this.trackTitleTargets.forEach(element => element.textContent = title);
  }

  setTrackSubtitle(subtitle: string) {
    this.trackSubtitleTargets.forEach(element => element.textContent = subtitle);
  }

  setTrackCount(index: number | null) {
    const text = index === null || !this.playlist ? '' : `Track ${index + 1} of ${this.playlist.tracks.length}`;
    this.trackCountTargets.forEach(element => element.textContent = text);
  }

  setRecordingUrl(url: string) {
    this.recordingLinkTargets.forEach(link => link.href = url || '#');
  }

  setPalette(palette: string) {
    [...this.element.style].filter(name => name.startsWith('--show-')).forEach(name => this.element.style.removeProperty(name));

    palette.split(';').forEach(declaration => {
      const [name, ...value] = declaration.split(':');
      if (name?.trim().startsWith('--show-')) this.element.style.setProperty(name.trim(), value.join(':').trim());
    });
  }

  resetAll() {
    this.resetTrack();

    if (this.playlist)
      this.playlist.tracks.forEach(track => {
        if (track.howl)
          track.howl.stop();
      });

    this.playlist = null;

    this.setPlaybackState(null);
    this.markPlayingRecording();

    this.element.dataset.id = "";
    this.element.dataset.slug = "";

    this.setTrackSubtitle("");
    this.setImageUrl("");
    this.setPalette("");
    this.hideFullscreenPlayer();

    this.setFavouriteIcon(null);

    // Invisible is used to prevent click events, opacity-0 is used for fade in/out
    if (this.hasContainerTarget) {
      this.containerTarget.classList.add('invisible');
      this.containerTarget.classList.add('opacity-0');
    }

    if (navigator.mediaSession)
      navigator.mediaSession.metadata = null;
  }

  setImageUrl(url: string) {
    this.thumbnailTargets.forEach(image => image.src = url);

    if (this.hasBackdropTarget)
      this.backdropTarget.src = url;
  }

  seekToTime(seconds: number) {
    if (this.playlist === null || this.currentTrackIdx === null) return;

    const track = this.playlist.tracks[this.currentTrackIdx];
    if (track?.howl == null) return;

    const duration = track.duration ?? track.howl.duration();
    const position = Math.max(0, Math.min(seconds, duration));

    track.howl.seek(position);
    this.updateTrackPosition();
  }

  seekRelative(offsetSecs: number) {
    if (this.playlist === null || this.currentTrackIdx === null) return;

    const howl = this.playlist.tracks[this.currentTrackIdx]?.howl;
    if (howl == null) return;

    this.seekToTime(howl.seek() + offsetSecs);
  }

  getFormattedTime(seconds: number) {
    return `${Math.floor(seconds / 60)}:${seconds % 60 < 10 ? '0' : ''}${Math.floor(seconds % 60)}`;
  }

  updateTrackPosition() {
    const currentTrack = this.playlist.tracks[this.currentTrackIdx].howl;
    const duration = this.playlist.tracks[this.currentTrackIdx].duration;

    if (currentTrack == null) {
      this.clearPositionInterval();
      return;
    }

    // TODO: If not playing, hide timestamp, remove value attribute from progress bar and remove progress-primary class

    let currentTime = currentTrack.seek();

    if (currentTime > duration) currentTime = duration;

    if (!this.isScrubbing) {
      this.setCurrentTime(this.getFormattedTime(currentTime));
      this.setProgressBar(currentTime / duration * 100);
    }

    if (navigator.mediaSession)
      navigator.mediaSession.setPositionState({
        duration: duration,
        position: currentTime,
        playbackRate: 1.0
      });
  }

  loadTrack(track: Track, isSubsequentPlay: boolean) {
    track.howl = new Howl({
      src: [track.url],
      preload: true,
      html5: !isSubsequentPlay,

      onload: () => {
        track.duration = track.howl.duration();
      },

      onplay: () => {
        this.setIsPlayingDisplay(true);
        this.setPlaybackState('playing');

        // If there is a next track, load it
        if (this.currentTrackIdx != this.playlist.tracks.length - 1) {
          if (this.playlist.tracks[this.currentTrackIdx + 1].howl == null)
            this.loadTrack(this.playlist.tracks[this.currentTrackIdx + 1], true);

          if (this.playlist.tracks[this.currentTrackIdx + 1].howl.state() == 'unloaded')
            this.playlist.tracks[this.currentTrackIdx + 1].howl.load();
        }

        this.setDuration(this.getFormattedTime(track.duration));

        this.updateTrackPosition();

        this.clearPositionInterval();
        this.interval = window.setInterval(this.updateTrackPosition.bind(this), 100);
      },

      onpause: () => {
        this.setIsPlayingDisplay(false);
        this.setPlaybackState('paused');
        this.clearPositionInterval();
      },

      onloaderror: () => {
        if (this.isCurrentTrack(track)) this.setPlaybackState('paused');
      },

      onplayerror: () => {
        if (this.isCurrentTrack(track)) this.setPlaybackState('paused');
      },

      onend: () => {
        if (this.currentTrackIdx == this.playlist.tracks.length - 1)
          this.resetAll();
        else
          this.playTrack(this.currentTrackIdx + 1, true);
      }
    });

    const audio: HTMLAudioElement | undefined = (track.howl as any)._sounds?.[0]?._node;

    if (audio instanceof HTMLAudioElement) {
      audio.addEventListener('waiting', () => {
        if (this.isCurrentTrack(track) && track.howl.playing()) this.setPlaybackState('buffering');
      });

      audio.addEventListener('playing', () => {
        if (this.isCurrentTrack(track)) this.setPlaybackState('playing');
      });
    }
  }

  isCurrentTrack(track: Track) {
    return this.playlist != null && this.currentTrackIdx !== null && this.playlist.tracks[this.currentTrackIdx] === track;
  }

  markPlayingRecording() {
    const id = this.playlist?.id;

    if (id)
      document.documentElement.dataset.playingRecording = id;
    else
      delete document.documentElement.dataset.playingRecording;

    document.querySelectorAll<HTMLElement>('.recording-card').forEach(card => {
      card.classList.toggle('is-playing', !!id && card.dataset.recordingId === id);
    });
  }

  setPlaybackState(state: 'playing' | 'paused' | 'buffering' | null) {
    if (state === null)
      delete document.documentElement.dataset.playerState;
    else
      document.documentElement.dataset.playerState = state;

    if (navigator.mediaSession)
      navigator.mediaSession.playbackState =
        state === null ? 'none' : state === 'paused' ? 'paused' : 'playing';
  }

  playTrack(index: number, isSubsequentPlay = false) {
    this.playlist.tracks.forEach(track => {
      if (track.howl) {
        track.howl.stop();
      }
    });

    this.resetTrack();

    this.currentTrackIdx = index;

    const track = this.playlist.tracks[index];

    this.setTrackActive(track);

    if (!track.howl) {
      this.loadTrack(track, isSubsequentPlay);
    }

    this.setPlaybackState('buffering');
    track.howl.play();
  }

  setCurrentTrackActive() {
    if (!this.playlist || !this.playlist.tracks || this.playlist.tracks.length === 0 || this.currentTrackIdx === null) return;
    const currentTrack = this.playlist.tracks[this.currentTrackIdx];
    this.setTrackActive(currentTrack);
  }

  setTrackActive(track: Track) {
    this.setTrackTitle(track.title);
    this.setTrackCount(this.playlist.tracks.indexOf(track));
    this.setRecordingUrl(track.recordingUrl);
    this.markPlayingRecording();

    document.querySelectorAll('.track.active').forEach(trackElement => {
      trackElement.classList.remove('active');
    });

    document.querySelectorAll<HTMLAnchorElement>('.track').forEach(trackElement => {
      if (trackElement.href === track.url) trackElement.classList.add('active');
    });

    if (navigator.mediaSession)
      navigator.mediaSession.metadata = new MediaMetadata({
        title: track.title,
        artist: this.playlist.artist,
        album: this.playlist.title,
        artwork: [{src: this.playlist.thumbnail}]
      });
  }
}
