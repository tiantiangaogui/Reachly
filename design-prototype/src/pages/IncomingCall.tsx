interface IncomingCallProps {
  friend: string
  onAccept: () => void
  onDecline: () => void
}

const avatars: Record<string, string> = {
  Mia: 'https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=200&h=200&fit=crop&auto=format',
  Jake: 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=200&h=200&fit=crop&auto=format',
  Tom: 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=200&h=200&fit=crop&auto=format',
  Alex: 'https://images.unsplash.com/photo-1438761681033-6461ffad8d80?w=200&h=200&fit=crop&auto=format',
}

export default function IncomingCall({ friend, onAccept, onDecline }: IncomingCallProps) {
  const img = avatars[friend] || avatars['Mia']

  return (
    <div
      className="flex flex-col h-full"
      style={{ background: 'linear-gradient(160deg, #FF7A45 0%, #FFB35C 60%, #FFC87A 100%)' }}
    >
      {/* Top info */}
      <div className="flex flex-col items-center pt-16 px-5">
        <p className="text-white/80 text-[15px] font-medium mb-1">Incoming video call</p>
        <h1 className="text-white text-[34px] font-bold mb-2">{friend}</h1>
        <div className="flex items-center gap-1.5 px-3 py-1 rounded-full bg-white/20">
          <svg width="14" height="14" viewBox="0 0 24 24" fill="white" opacity="0.9">
            <path d="M17 10.5V7c0-.55-.45-1-1-1H4c-.55 0-1 .45-1 1v10c0 .55.45 1 1 1h12c.55 0 1-.45 1-1v-3.5l4 4v-11l-4 4z"/>
          </svg>
          <span className="text-white/90 text-[13px] font-medium">Video · Daily Hello quest</span>
        </div>
      </div>

      {/* Avatar with pulse rings */}
      <div className="flex-1 flex items-center justify-center">
        <div className="relative flex items-center justify-center">
          {/* Rings */}
          <div className="absolute w-[200px] h-[200px] rounded-full border-2 border-white/30 animate-pulse-ring"/>
          <div className="absolute w-[175px] h-[175px] rounded-full border-2 border-white/40 animate-pulse-ring" style={{ animationDelay: '0.4s' }}/>
          <img
            src={img}
            alt={friend}
            className="w-[140px] h-[140px] rounded-full object-cover border-4 border-white shadow-elevated relative z-10"
          />
        </div>
      </div>

      {/* Controls */}
      <div className="px-10 pb-14 flex justify-center gap-16">
        {/* Decline */}
        <button
          onClick={onDecline}
          className="flex flex-col items-center gap-3 active:scale-95 transition-transform"
        >
          <div className="w-[64px] h-[64px] rounded-full flex items-center justify-center shadow-elevated" style={{ background: '#D64545' }}>
            <svg width="30" height="30" viewBox="0 0 24 24" fill="white">
              <path d="M12 9c-1.6 0-3.15.25-4.6.72v3.1c0 .39-.23.74-.56.9-.98.49-1.87 1.12-2.66 1.85-.18.18-.43.28-.7.28-.28 0-.53-.11-.71-.29L.29 13.08c-.18-.17-.29-.42-.29-.7 0-.28.11-.53.29-.71C3.34 8.78 7.46 7 12 7s8.66 1.78 11.71 4.67c.18.18.29.43.29.71 0 .28-.11.53-.29.71l-2.48 2.48c-.18.18-.43.29-.71.29-.27 0-.52-.1-.7-.28-.79-.73-1.68-1.36-2.66-1.85-.33-.16-.56-.5-.56-.9V9.72C15.15 9.25 13.6 9 12 9z"/>
            </svg>
          </div>
          <span className="text-white/90 text-[13px] font-medium">Decline</span>
        </button>

        {/* Accept */}
        <button
          onClick={onAccept}
          className="flex flex-col items-center gap-3 active:scale-95 transition-transform"
        >
          <div className="w-[64px] h-[64px] rounded-full flex items-center justify-center shadow-elevated" style={{ background: '#3E8E5A' }}>
            <svg width="30" height="30" viewBox="0 0 24 24" fill="white">
              <path d="M17 10.5V7c0-.55-.45-1-1-1H4c-.55 0-1 .45-1 1v10c0 .55.45 1 1 1h12c.55 0 1-.45 1-1v-3.5l4 4v-11l-4 4z"/>
            </svg>
          </div>
          <span className="text-white/90 text-[13px] font-medium">Accept</span>
        </button>
      </div>
    </div>
  )
}
