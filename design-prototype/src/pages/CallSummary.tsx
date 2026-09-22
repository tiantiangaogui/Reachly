interface CallSummaryProps {
  friend: string
  onViewReward: () => void
  onDone: () => void
}

export default function CallSummary({ friend, onViewReward, onDone }: CallSummaryProps) {
  const success = true

  return (
    <div className="flex flex-col h-full bg-background">
      <div className="flex flex-col items-center px-5 pt-10 pb-8 flex-1">
        {/* Call ended header */}
        <p className="text-[15px] text-ink-secondary font-medium mb-2">Call ended</p>

        {/* Duration */}
        <div className="mb-4">
          <span className="text-[60px] font-bold text-ink tabular leading-none">08:42</span>
        </div>

        {/* Quality chips */}
        <div className="flex items-center gap-3 mb-8">
          <div className="flex items-center gap-1.5 px-3 py-1.5 rounded-full" style={{ background: '#E4F0D9' }}>
            <svg width="14" height="14" viewBox="0 0 24 24" fill="#7BA05B">
              <path d="M9 16.17L4.83 12l-1.42 1.41L9 19 21 7l-1.41-1.41z"/>
            </svg>
            <span className="text-[13px] font-semibold" style={{ color: '#7BA05B' }}>You both stayed</span>
          </div>
          <div className="flex items-center gap-1.5 px-3 py-1.5 rounded-full bg-stroke/40">
            <span className="text-[13px] font-medium text-ink-secondary">Great connection</span>
          </div>
        </div>

        {/* Result card */}
        {success ? (
          <div
            className="w-full rounded-[20px] p-5 mb-8 flex flex-col items-center gap-3 animate-float-up"
            style={{ background: 'linear-gradient(135deg, #E4F0D9, #F0FAE8)', border: '1.5px solid #C8E6C0' }}
          >
            <div className="w-14 h-14 rounded-full flex items-center justify-center" style={{ background: '#7BA05B' }}>
              <svg width="28" height="28" viewBox="0 0 24 24" fill="white">
                <path d="M9 16.17L4.83 12l-1.42 1.41L9 19 21 7l-1.41-1.41z"/>
              </svg>
            </div>
            <p className="text-[18px] font-bold" style={{ color: '#3E7A3E' }}>Quest completed!</p>
            <p className="text-[14px] text-ink-secondary text-center">Daily Hello with {friend} — 8 min 42 sec</p>
          </div>
        ) : (
          <div
            className="w-full rounded-[20px] p-5 mb-8 flex flex-col items-center gap-3 animate-float-up"
            style={{ background: '#FFF7EE', border: '1.5px solid #FFE3D4' }}
          >
            <p className="text-[18px] font-bold" style={{ color: '#F5A623' }}>Almost there!</p>
            <p className="text-[14px] text-ink-secondary text-center">3 more minutes would've done it. Next time!</p>
          </div>
        )}

        {/* Call details */}
        <div className="w-full bg-surface rounded-[16px] shadow-card p-4 mb-auto">
          <div className="flex items-center justify-between py-1.5">
            <span className="text-[14px] text-ink-secondary">With</span>
            <div className="flex items-center gap-2">
              <img
                src="https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=32&h=32&fit=crop&auto=format"
                className="w-6 h-6 rounded-full object-cover"
                alt={friend}
              />
              <span className="text-[14px] font-semibold text-ink">{friend}</span>
            </div>
          </div>
          <div className="w-full h-px bg-stroke my-1"/>
          <div className="flex items-center justify-between py-1.5">
            <span className="text-[14px] text-ink-secondary">Duration</span>
            <span className="text-[14px] font-semibold text-ink tabular">8 min 42 sec</span>
          </div>
          <div className="w-full h-px bg-stroke my-1"/>
          <div className="flex items-center justify-between py-1.5">
            <span className="text-[14px] text-ink-secondary">Type</span>
            <span className="text-[14px] font-semibold text-ink">Video call</span>
          </div>
        </div>

        {/* Actions */}
        <div className="w-full flex flex-col gap-3 mt-6">
          {success && (
            <button
              onClick={onViewReward}
              className="w-full h-[52px] rounded-full font-bold text-[17px] text-white active:scale-[0.98] transition-transform"
              style={{ background: 'linear-gradient(135deg, #FF8A5C, #FF7A45)' }}
            >
              View reward 🎉
            </button>
          )}
          <button
            onClick={onDone}
            className="w-full h-[48px] rounded-full font-semibold text-[16px] text-ink-secondary border border-stroke bg-surface"
          >
            Done
          </button>
        </div>
      </div>
    </div>
  )
}
