interface UnlockProps {
  onDone: () => void
}

export default function Unlock({ onDone }: UnlockProps) {
  return (
    <div
      className="flex flex-col h-full items-center justify-between px-5 py-14"
      style={{ background: 'linear-gradient(160deg, #2B1A12 0%, #4A2010 50%, #7A3520 100%)' }}
    >
      {/* Particles / stars */}
      <div className="absolute inset-0 pointer-events-none overflow-hidden">
        {[...Array(20)].map((_, i) => (
          <div
            key={i}
            className="absolute rounded-full"
            style={{
              width: 3 + (i % 3) * 2,
              height: 3 + (i % 3) * 2,
              background: ['#FFB35C','#FF7A45','#FFD36B','#FFF5EE'][i % 4],
              left: `${5 + (i * 19) % 90}%`,
              top: `${5 + (i * 13) % 90}%`,
              opacity: 0.6,
              animation: `float-up ${0.8 + i * 0.12}s ease-out forwards`,
              animationDelay: `${i * 0.06}s`,
            }}
          />
        ))}
      </div>

      <div className="flex flex-col items-center flex-1 justify-center relative z-10">
        {/* Badge */}
        <p className="text-white/60 text-[15px] font-medium mb-6 uppercase tracking-widest">Achievement Unlocked</p>

        <div className="relative mb-8 animate-scale-pop">
          {/* Glow */}
          <div
            className="absolute inset-[-28px] rounded-full"
            style={{ background: 'radial-gradient(circle, rgba(255,122,69,0.45) 0%, rgba(165,107,255,0.2) 50%, transparent 70%)' }}
          />
          {/* Badge ring with shimmer */}
          <div
            className="w-[120px] h-[120px] rounded-full flex items-center justify-center relative overflow-hidden"
            style={{ background: 'linear-gradient(135deg, #FF7A45, #A56BFF, #FF7A45)', padding: 3 }}
          >
            <div className="w-full h-full rounded-full flex items-center justify-center"
              style={{ background: 'linear-gradient(135deg, #4A2010, #7A3520)' }}>
              <span className="text-[52px]">🍀</span>
            </div>
          </div>
          {/* Light rays */}
          {[...Array(8)].map((_, i) => (
            <div
              key={i}
              className="absolute w-[2px] h-[24px] rounded-full"
              style={{
                background: 'linear-gradient(to top, rgba(255,179,92,0.8), transparent)',
                transformOrigin: 'bottom center',
                bottom: '50%',
                left: '50%',
                transform: `translateX(-50%) rotate(${i * 45}deg) translateY(-68px)`,
                opacity: 0.7,
              }}
            />
          ))}
        </div>

        {/* Badge name */}
        <h1 className="text-white text-[32px] font-bold mb-2 text-center animate-float-up" style={{ animationDelay: '0.3s' }}>
          Lucky Saturdays
        </h1>
        <p className="text-white/60 text-[15px] text-center mb-8 animate-float-up" style={{ animationDelay: '0.4s' }}>
          Made a call on 7 consecutive Saturdays
        </p>

        {/* Reward */}
        <div
          className="flex items-center gap-3 px-6 py-3 rounded-[16px] animate-float-up"
          style={{
            background: 'rgba(255,255,255,0.12)',
            backdropFilter: 'blur(8px)',
            border: '1px solid rgba(255,255,255,0.15)',
            animationDelay: '0.5s',
          }}
        >
          <span className="text-[28px]">✨</span>
          <div>
            <p className="text-[13px] text-white/60 font-medium">Reward earned</p>
            <p className="text-[22px] font-bold" style={{ color: '#FFD36B' }}>+250 Ember · +350 XP</p>
          </div>
        </div>
      </div>

      {/* CTA */}
      <button
        onClick={onDone}
        className="w-full h-[52px] rounded-full font-bold text-[17px] bg-white text-ink shadow-elevated active:scale-[0.98] transition-transform relative z-10"
      >
        Nice! 🎊
      </button>
    </div>
  )
}
