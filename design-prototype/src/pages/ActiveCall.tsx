import { useState, useEffect } from 'react'

interface ActiveCallProps {
  friend: string
  onEnd: () => void
}

const avatars: Record<string, string> = {
  Mia: 'https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=393&h=700&fit=crop&auto=format',
  Jake: 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=393&h=700&fit=crop&auto=format',
  Tom: 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=393&h=700&fit=crop&auto=format',
  Alex: 'https://images.unsplash.com/photo-1438761681033-6461ffad8d80?w=393&h=700&fit=crop&auto=format',
}

function useTimer() {
  const [seconds, setSeconds] = useState(0)
  useEffect(() => {
    const id = setInterval(() => setSeconds(s => s + 1), 1000)
    return () => clearInterval(id)
  }, [])
  const mm = String(Math.floor(seconds / 60)).padStart(2, '0')
  const ss = String(seconds % 60).padStart(2, '0')
  return `00:${mm}:${ss}`
}

export default function ActiveCall({ friend, onEnd }: ActiveCallProps) {
  const [muted, setMuted] = useState(false)
  const [camOff, setCamOff] = useState(false)
  const [weakNet, setWeakNet] = useState(false)
  const timer = useTimer()
  const img = avatars[friend] || avatars['Mia']

  return (
    <div className="relative h-full overflow-hidden bg-ink">
      {/* Remote video */}
      <img
        src={img}
        alt={friend}
        className="absolute inset-0 w-full h-full object-cover"
      />
      <div className="absolute inset-0 bg-gradient-to-b from-ink/40 via-transparent to-ink/60"/>

      {/* Weak network banner */}
      {weakNet && (
        <div className="absolute top-2 left-4 right-4 flex items-center gap-2 px-4 py-2.5 rounded-[12px] z-20"
          style={{ background: 'rgba(245, 166, 35, 0.92)', backdropFilter: 'blur(8px)' }}>
          <svg width="16" height="16" viewBox="0 0 24 24" fill="white">
            <path d="M1 9l2 2c4.97-4.97 13.03-4.97 18 0l2-2C16.93 2.93 7.08 2.93 1 9zm8 8l3 3 3-3a4.237 4.237 0 0 0-6 0zm-4-4l2 2a7.074 7.074 0 0 1 10 0l2-2C15.14 9.14 8.87 9.14 5 13z"/>
          </svg>
          <span className="text-white text-[13px] font-semibold flex-1">Network is shaky — switch to voice?</span>
          <button className="text-white text-[13px] font-bold">Switch</button>
          <button onClick={() => setWeakNet(false)} className="text-white/70 ml-1">
            <svg width="14" height="14" viewBox="0 0 24 24" fill="currentColor">
              <path d="M19 6.41L17.59 5 12 10.59 6.41 5 5 6.41 10.59 12 5 17.59 6.41 19 12 13.41 17.59 19 19 17.59 13.41 12z"/>
            </svg>
          </button>
        </div>
      )}

      {/* Top overlay: timer + quest progress */}
      <div className="absolute top-4 left-4 flex flex-col gap-2 z-10">
        <div className="flex items-center gap-2 px-3 py-1.5 rounded-[10px]" style={{ background: 'rgba(0,0,0,0.45)', backdropFilter: 'blur(8px)' }}>
          <div className="w-2 h-2 rounded-full bg-secondary animate-pulse"/>
          <span className="text-white text-[16px] font-bold tabular">{timer}</span>
        </div>
        <div className="px-3 py-1 rounded-[8px]" style={{ background: 'rgba(255,122,69,0.85)', backdropFilter: 'blur(6px)' }}>
          <span className="text-white text-[12px] font-semibold">4 min to go</span>
        </div>
      </div>

      {/* Weak network toggle (demo) */}
      <button
        onClick={() => setWeakNet(v => !v)}
        className="absolute top-4 right-4 px-2.5 py-1 rounded-[8px] z-10"
        style={{ background: 'rgba(0,0,0,0.35)', backdropFilter: 'blur(6px)' }}
      >
        <svg width="18" height="18" viewBox="0 0 24 24" fill="white" opacity="0.7">
          <path d="M1 9l2 2c4.97-4.97 13.03-4.97 18 0l2-2C16.93 2.93 7.08 2.93 1 9zm8 8l3 3 3-3a4.237 4.237 0 0 0-6 0zm-4-4l2 2a7.074 7.074 0 0 1 10 0l2-2C15.14 9.14 8.87 9.14 5 13z"/>
        </svg>
      </button>

      {/* Self-view */}
      <div className="absolute bottom-[100px] right-4 w-[90px] h-[120px] rounded-[14px] overflow-hidden border-2 border-white shadow-elevated z-10">
        <img
          src="https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=90&h=120&fit=crop&auto=format"
          alt="You"
          className="w-full h-full object-cover"
          style={{ filter: camOff ? 'brightness(0.1)' : 'none' }}
        />
        {camOff && (
          <div className="absolute inset-0 flex items-center justify-center bg-ink/80">
            <svg width="24" height="24" viewBox="0 0 24 24" fill="white" opacity="0.6">
              <path d="M21 6.5l-4-4-14 14 1.41 1.41 2.51-2.51c.96.36 1.99.6 3.08.6 5.52 0 10-4.48 10-10 0-1.09-.24-2.12-.6-3.08L21 6.5zm-7.5-1c2.76 0 5 2.24 5 5 0 .51-.1 1-.24 1.46L9.04 7.54C9.5 6.1 11.1 5.5 13.5 5.5z"/>
            </svg>
          </div>
        )}
      </div>

      {/* Control bar */}
      <div
        className="absolute bottom-0 left-0 right-0 z-10 px-6 py-4"
        style={{ background: 'rgba(0,0,0,0.55)', backdropFilter: 'blur(16px)' }}
      >
        <div className="flex items-center justify-around">
          {/* Mute */}
          <button
            onClick={() => setMuted(v => !v)}
            className="flex flex-col items-center gap-1.5 active:scale-95 transition-transform"
          >
            <div className={`w-[52px] h-[52px] rounded-full flex items-center justify-center ${muted ? 'bg-white' : 'bg-white/20'}`}>
              <svg width="22" height="22" viewBox="0 0 24 24" fill={muted ? '#D64545' : 'white'}>
                {muted
                  ? <path d="M19 11h-1.7c0 .74-.16 1.43-.43 2.05l1.23 1.23c.56-.98.9-2.09.9-3.28zm-4.02.17c0-.06.02-.11.02-.17V5c0-1.66-1.34-3-3-3S9 3.34 9 5v.18l5.98 5.99zM4.27 3L3 4.27l6.01 6.01V11c0 1.66 1.33 3 2.99 3 .22 0 .44-.03.65-.08l1.66 1.66c-.71.33-1.5.52-2.31.52-2.76 0-5.3-2.1-5.3-5.1H5c0 3.41 2.72 6.23 6 6.72V21h2v-3.28c.91-.13 1.77-.45 2.54-.9L19.73 21 21 19.73 4.27 3z"/>
                  : <path d="M12 14c1.66 0 2.99-1.34 2.99-3L15 5c0-1.66-1.34-3-3-3S9 3.34 9 5v6c0 1.66 1.34 3 3 3zm5.3-3c0 3-2.54 5.1-5.3 5.1S6.7 14 6.7 11H5c0 3.41 2.72 6.23 6 6.72V21h2v-3.28c3.28-.48 6-3.3 6-6.72h-1.7z"/>
                }
              </svg>
            </div>
            <span className="text-white/80 text-[11px]">{muted ? 'Unmute' : 'Mute'}</span>
          </button>

          {/* Camera */}
          <button
            onClick={() => setCamOff(v => !v)}
            className="flex flex-col items-center gap-1.5 active:scale-95 transition-transform"
          >
            <div className={`w-[52px] h-[52px] rounded-full flex items-center justify-center ${camOff ? 'bg-white' : 'bg-white/20'}`}>
              <svg width="22" height="22" viewBox="0 0 24 24" fill={camOff ? '#D64545' : 'white'}>
                {camOff
                  ? <path d="M21 6.5l-4-4-14 14 1.41 1.41 2.51-2.51c.96.36 1.99.6 3.08.6 5.52 0 10-4.48 10-10 0-1.09-.24-2.12-.6-3.08L21 6.5z"/>
                  : <path d="M17 10.5V7c0-.55-.45-1-1-1H4c-.55 0-1 .45-1 1v10c0 .55.45 1 1 1h12c.55 0 1-.45 1-1v-3.5l4 4v-11l-4 4z"/>
                }
              </svg>
            </div>
            <span className="text-white/80 text-[11px]">{camOff ? 'Show cam' : 'Camera'}</span>
          </button>

          {/* Hang up */}
          <button
            onClick={onEnd}
            className="flex flex-col items-center gap-1.5 active:scale-95 transition-transform"
          >
            <div className="w-[64px] h-[64px] rounded-full flex items-center justify-center" style={{ background: '#D64545' }}>
              <svg width="28" height="28" viewBox="0 0 24 24" fill="white">
                <path d="M12 9c-1.6 0-3.15.25-4.6.72v3.1c0 .39-.23.74-.56.9-.98.49-1.87 1.12-2.66 1.85-.18.18-.43.28-.7.28-.28 0-.53-.11-.71-.29L.29 13.08c-.18-.17-.29-.42-.29-.7 0-.28.11-.53.29-.71C3.34 8.78 7.46 7 12 7s8.66 1.78 11.71 4.67c.18.18.29.43.29.71 0 .28-.11.53-.29.71l-2.48 2.48c-.18.18-.43.29-.71.29-.27 0-.52-.1-.7-.28-.79-.73-1.68-1.36-2.66-1.85-.33-.16-.56-.5-.56-.9V9.72C15.15 9.25 13.6 9 12 9z"/>
              </svg>
            </div>
            <span className="text-white/80 text-[11px]">End</span>
          </button>

          {/* Switch to voice */}
          <button className="flex flex-col items-center gap-1.5 active:scale-95 transition-transform">
            <div className="w-[52px] h-[52px] rounded-full flex items-center justify-center bg-white/20">
              <svg width="22" height="22" viewBox="0 0 24 24" fill="white">
                <path d="M6.6 10.8c1.4 2.8 3.8 5.1 6.6 6.6l2.2-2.2c.3-.3.7-.4 1-.2 1.1.4 2.3.6 3.6.6.6 0 1 .4 1 1V20c0 .6-.4 1-1 1-9.4 0-17-7.6-17-17 0-.6.4-1 1-1h3.5c.6 0 1 .4 1 1 0 1.3.2 2.5.6 3.6.1.3 0 .7-.2 1L6.6 10.8z"/>
              </svg>
            </div>
            <span className="text-white/80 text-[11px]">Voice</span>
          </button>
        </div>
      </div>
    </div>
  )
}
