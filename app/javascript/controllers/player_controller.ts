import {Controller} from "@hotwired/stimulus"
import {IsSlugFavourited} from "../db"
import {Howl, Howler} from 'howler'
import {Playlist, Track} from "../interfaces"

Howler.autoSuspend = false;

export default class PlayerController extends Controller<HTMLElement> {
  static targets = [
    "container", "currentTime", "duration", "progress", "trackTitle", "trackSubtitle", "isPlaying", "isPlayingMobile",
    "thumbnail", "mobilePlayer", "mobilePlayerThumbnail", "mobilePlayerBackdrop", "mobilePlayerTrackTitle",
    "mobilePlayerTrackSubtitle", "mobilePlayerProgress", "mobilePlayerCurrentTime", "mobilePlayerDuration",
    "mobilePlayerIsPlaying", "favouriteIcon", "mobilePlayerFavouriteIcon", "volumeControl", "isMuted"
  ];

  declare readonly containerTarget: HTMLElement;
  declare readonly currentTimeTarget: HTMLElement;
  declare readonly durationTarget: HTMLElement;
  declare readonly progressTarget: HTMLProgressElement;
  declare readonly trackTitleTarget: HTMLElement;
  declare readonly trackSubtitleTarget: HTMLElement;
  declare readonly isPlayingTarget: HTMLInputElement;
  declare readonly isPlayingMobileTarget: HTMLInputElement;
  declare readonly thumbnailTarget: HTMLImageElement;
  declare readonly mobilePlayerTarget: HTMLElement;
  declare readonly mobilePlayerThumbnailTarget: HTMLImageElement;
  declare readonly mobilePlayerBackdropTarget: HTMLImageElement;
  declare readonly mobilePlayerTrackTitleTarget: HTMLElement;
  declare readonly mobilePlayerTrackSubtitleTarget: HTMLElement;
  declare readonly mobilePlayerProgressTarget: HTMLProgressElement;
  declare readonly mobilePlayerCurrentTimeTarget: HTMLElement;
  declare readonly mobilePlayerDurationTarget: HTMLElement;
  declare readonly mobilePlayerIsPlayingTarget: HTMLInputElement;
  declare readonly favouriteIconTarget: HTMLElement;
  declare readonly mobilePlayerFavouriteIconTarget: HTMLElement;
  declare readonly volumeControlTarget: HTMLInputElement;
  declare readonly isMutedTarget: HTMLInputElement

  declare readonly hasContainerTarget: boolean;
  declare readonly hasDurationTarget: boolean;
  declare readonly hasTrackTitleTarget: boolean;
  declare readonly hasTrackSubtitleTarget: boolean;
  declare readonly hasIsPlayingMobileTarget: boolean;
  declare readonly hasThumbnailTarget: boolean;
  declare readonly hasFavouriteIconTarget: boolean;
  declare readonly hasVolumeControlTarget: boolean;
  declare readonly hasIsMutedTarget: boolean;

  declare readonly hasMobilePlayerTarget: boolean;
  declare readonly hasMobilePlayerFavouriteIconTarget: boolean;
  declare readonly hasMobilePlayerIsPlayingTarget: boolean;
  declare readonly hasMobilePlayerCurrentTimeTarget: boolean;
  declare readonly hasMobilePlayerDurationTarget: boolean;
  declare readonly hasMobilePlayerProgressTarget: boolean;
  declare readonly hasMobilePlayerTrackTitleTarget: boolean;
  declare readonly hasMobilePlayerTrackSubtitleTarget: boolean;
  declare readonly hasMobilePlayerThumbnailTarget: boolean;
  declare readonly hasMobilePlayerBackdropTarget: boolean;

  mobileBreakpointPx: number;
  iOS: boolean;

  playlist: Playlist | null;

  currentTrackIdx: number | null = null;
  interval: number | null = null; // Used to update timestamp and progress bar

  isEmbedPlayer: boolean;

  defaultSeekOffsetSeconds = 10;

  // Events
  showMobilePlayerUIIfMobile() {
    // If screen width is wider than mobileBreakpointPx, don't show mobile player UI
    if (window.innerWidth > this.mobileBreakpointPx) return;

    this.showMobilePlayerUI();
  }

  showMobilePlayerUI() {
    if (!this.hasMobilePlayerTarget) return;
    this.mobilePlayerTarget.classList.remove('translate-y-full');
  }

  hideMobilePlayerUI() {
    if (!this.hasMobilePlayerTarget) return;
    this.mobilePlayerTarget.classList.add('translate-y-full');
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

      this.setTrackSubtitle(playlist.title);
      this.setImageUrl(playlist.thumbnail);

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

  playPause() {
    if (this.playlist === null || this.currentTrackIdx === null) {
      if (!this.isEmbedPlayer)
        return;

      document.querySelector<HTMLElement>(
        '[data-controller="playlist"]:not(.hidden) .track'
      )?.click();
      return;
    }

    const isPlaying = !this.isPlayingTarget.checked;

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

  goToCurrentTrackRecording() {
    if (this.currentTrackIdx === null) return;

    window.dispatchEvent(new CustomEvent('player:show-recording', { detail: { id: this.playlist.id } }));
    window.Turbo.visit(this.playlist.tracks[this.currentTrackIdx].recordingUrl);
  }

  changeVolume(event: InputEvent) {
    const value = parseInt((event.currentTarget as HTMLInputElement).value) / 100;
    this.setVolume(value);
  }

  setVolume(value: number) {
    if (this.hasVolumeControlTarget)
      this.volumeControlTarget.value = (value * 100).toString();

    Howler.volume(value);
  }

  toggleFavourite() {
    const slug = this.getCurrentPlaylistSlug();
    this.dispatch('toggleFavourite', {detail: {slug}});
  }

  toggleMuted() {
    const isMuted = this.hasIsMutedTarget && !this.isMutedTarget.checked;
    this.setIsMuted(isMuted);
  }

  setIsMuted(isMuted: boolean) {
    if (this.hasIsMutedTarget)
      this.isMutedTarget.checked = isMuted;

    Howler.mute(isMuted);

    if (this.hasVolumeControlTarget) {
      this.volumeControlTarget.disabled = isMuted;
      this.volumeControlTarget.classList.toggle('cursor-not-allowed', isMuted);
      this.volumeControlTarget.classList.toggle('opacity-50', isMuted);
    }
  }

  // Internal

  // Called on initial page load only
  initialize() {
    this.mobileBreakpointPx = 1024;

    window.addEventListener('player:play-pause', () => this.playPause());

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
    switch (isFavourite) {
      case true: {
        if (this.hasFavouriteIconTarget) {
          this.favouriteIconTarget.classList.add('active');
          this.favouriteIconTarget.classList.remove('hidden');
        }

        if (this.hasMobilePlayerFavouriteIconTarget) {
          this.mobilePlayerFavouriteIconTarget.classList.add('active');
          this.mobilePlayerFavouriteIconTarget.classList.remove('hidden');
        }

        break;
      }

      case false: {
        if (this.hasFavouriteIconTarget) {
          this.favouriteIconTarget.classList.remove('active');
          this.favouriteIconTarget.classList.remove('hidden');
        }

        if (this.hasMobilePlayerFavouriteIconTarget) {
          this.mobilePlayerFavouriteIconTarget.classList.remove('active');
          this.mobilePlayerFavouriteIconTarget.classList.remove('hidden');
        }

        break;
      }

      case null: {
        if (this.hasFavouriteIconTarget)
          this.favouriteIconTarget.classList.add('hidden');

        if (this.hasMobilePlayerFavouriteIconTarget)
          this.mobilePlayerFavouriteIconTarget.classList.add('hidden');

        break;
      }
    }
  }

  setIsPlayingDisplay(isPlaying: boolean) {
    this.isPlayingTarget.checked = isPlaying;

    if (this.hasIsPlayingMobileTarget)
      this.isPlayingMobileTarget.checked = isPlaying;

    if (this.hasMobilePlayerIsPlayingTarget)
      this.mobilePlayerIsPlayingTarget.checked = isPlaying
  }

  setCurrentTime(time: string) {
    this.currentTimeTarget.textContent = time;

    if (this.hasMobilePlayerCurrentTimeTarget)
      this.mobilePlayerCurrentTimeTarget.textContent = time;
  }

  setDuration(time: string) {
    if (this.hasDurationTarget)
      this.durationTarget.textContent = time;

    if (this.hasMobilePlayerDurationTarget)
      this.mobilePlayerDurationTarget.textContent = time;
  }

  setProgressBar(value: number | null = null) {
    if (value === null) {
      this.progressTarget.removeAttribute("value");
      this.progressTarget.classList.remove('progress-primary');

      if (this.hasMobilePlayerProgressTarget) {
        this.mobilePlayerProgressTarget.removeAttribute("value");
        this.mobilePlayerProgressTarget.classList.remove('progress-primary');
      }
    } else {
      this.progressTarget.setAttribute("value", value.toString());
      this.progressTarget.classList.add('progress-primary');

      if (this.hasMobilePlayerProgressTarget) {
        this.mobilePlayerProgressTarget.setAttribute("value", value.toString());
        this.mobilePlayerProgressTarget.classList.add('progress-primary');
      }
    }
  }

  setTrackTitle(title: string) {
    if (this.hasTrackTitleTarget)
      this.trackTitleTarget.textContent = title;

    if (this.hasMobilePlayerTrackTitleTarget)
      this.mobilePlayerTrackTitleTarget.textContent = title;
  }

  setTrackSubtitle(subtitle: string) {
    if (this.hasTrackSubtitleTarget)
      this.trackSubtitleTarget.textContent = subtitle;

    if (this.hasMobilePlayerTrackSubtitleTarget)
      this.mobilePlayerTrackSubtitleTarget.textContent = subtitle;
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
    if (this.hasThumbnailTarget)
      this.thumbnailTarget.src = url;

    if (this.hasMobilePlayerThumbnailTarget)
      this.mobilePlayerThumbnailTarget.src = url;

    if (this.hasMobilePlayerBackdropTarget)
      this.mobilePlayerBackdropTarget.src = url;//.style.backgroundImage = `url(${url})`;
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

    this.setCurrentTime(this.getFormattedTime(currentTime));

    const percentPlayed = currentTime / this.playlist.tracks[this.currentTrackIdx].duration;

    this.setProgressBar(percentPlayed * 100);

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
