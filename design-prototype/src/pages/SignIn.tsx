interface SignInProps {
  onSignIn: () => void
}

const FlameIcon = () => (
  <svg width="40" height="48" viewBox="0 0 40 48" fill="none">
    <defs>
      <linearGradient id="flame1" x1="20" y1="48" x2="20" y2="0" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stopColor="#F0453B"/>
        <stop offset="50%" stopColor="#FF7A45"/>
        <stop offset="100%" stopColor="#FFB35C"/>
      </linearGradient>
    </defs>
    <path d="M20 2C20 2 9 12 9 23C9 29.5 12 34 16 36C15 32 16.5 28.5 19 26C20 30 22 30.5 22 26C22 26 27 30 27 35C27 36.5 26.5 37.5 26 38.5C29 36.5 31 32 31 27C31 22 25 15 20 2Z" fill="url(#flame1)"/>
    <path d="M20 30C18 30 16 32 16 35C16 37.5 17.5 39.5 20 40C22.5 39.5 24 37.5 24 35C24 32 22 30 20 30Z" fill="#FFF" opacity="0.3"/>
  </svg>
)

const AppleIcon = () => (
  <svg width="20" height="20" viewBox="0 0 20 20" fill="currentColor">
    <path d="M14.5 10.55c-.02-2.02 1.66-2.99 1.73-3.04-0.94-1.38-2.41-1.57-2.93-1.59-1.25-.13-2.44.74-3.07.74-.63 0-1.61-.72-2.65-.7-1.36.02-2.62.79-3.32 2.02-1.42 2.46-.36 6.1 1.02 8.1.68.98 1.49 2.08 2.55 2.04 1.02-.04 1.41-.66 2.64-.66 1.23 0 1.58.66 2.66.64 1.1-.02 1.8-.99 2.47-1.98.78-1.13 1.1-2.23 1.12-2.29-.02-.01-2.22-.85-2.24-3.29zM12.45 4.17c.56-.68.94-1.63.84-2.57-.81.03-1.79.54-2.37 1.22-.52.6-.97 1.56-.85 2.48.9.07 1.82-.46 2.38-1.13z"/>
  </svg>
)

export default function SignIn({ onSignIn }: SignInProps) {
  return (
    <div className="flex flex-col h-full bg-background px-5 pt-4">
      {/* Brand */}
      <div className="flex flex-col items-center mt-16 mb-14">
        <FlameIcon />
        <span className="mt-3 text-[28px] font-bold text-ink tracking-tight">Reachly</span>
        <span className="mt-1 text-[15px] text-ink-secondary">Stay close to who matters</span>
      </div>

      {/* Illustration area */}
      <div className="flex justify-center mb-14">
        <div
          className="w-[220px] h-[160px] rounded-[20px] overflow-hidden"
          style={{ background: 'linear-gradient(135deg, #FFE3D4 0%, #FFF5EE 100%)' }}
        >
          {/* Two avatars connected illustration */}
          <div className="w-full h-full flex items-center justify-center gap-4">
            <div className="flex flex-col items-center gap-2">
              <img
                src="https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=64&h=64&fit=crop&auto=format"
                className="w-14 h-14 rounded-full object-cover border-2 border-white shadow-card"
                alt="User"
              />
              <div className="w-10 h-1.5 rounded-full bg-primary-soft"/>
            </div>
            <svg width="32" height="32" viewBox="0 0 32 32" fill="none">
              <path d="M16 6c-1 0-1.5 0.4-2 1L8 16l6 9c0.5 0.6 1 1 2 1s1.5-0.4 2-1l6-9-6-9c-0.5-0.6-1-1-2-1z" fill="#FF7A45" opacity="0.3"/>
              <path d="M16 10l-4 6 4 6 4-6-4-6z" fill="#FF7A45"/>
            </svg>
            <div className="flex flex-col items-center gap-2">
              <img
                src="https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=64&h=64&fit=crop&auto=format"
                className="w-14 h-14 rounded-full object-cover border-2 border-white shadow-card"
                alt="Friend"
              />
              <div className="w-10 h-1.5 rounded-full bg-secondary-soft"/>
            </div>
          </div>
        </div>
      </div>

      {/* Heading */}
      <div className="text-center mb-10">
        <h1 className="text-[26px] font-bold text-ink leading-tight">Welcome</h1>
        <p className="mt-2 text-[15px] text-ink-secondary">Turn "we should catch up" into<br/>an actual call.</p>
      </div>

      {/* Sign-in buttons */}
      <div className="flex flex-col gap-3">
        <button
          onClick={onSignIn}
          className="flex items-center justify-center gap-3 h-[52px] rounded-full bg-ink text-white font-semibold text-[15px] active:opacity-90 transition-opacity"
        >
          <AppleIcon />
          Continue with Apple
        </button>
        <button
          onClick={onSignIn}
          className="flex items-center justify-center gap-3 h-[52px] rounded-full bg-surface text-ink font-semibold text-[15px] border border-stroke active:opacity-90 transition-opacity"
        >
          <svg width="20" height="20" viewBox="0 0 20 20">
            <path d="M19.6 10.23c0-.68-.06-1.36-.18-2.02H10v3.82h5.38c-.23 1.25-.94 2.3-2 3v2.47h3.24c1.9-1.75 3-4.33 3-7.27z" fill="#4285F4"/>
            <path d="M10 20c2.7 0 4.97-.9 6.62-2.43l-3.23-2.51c-.9.6-2.04.96-3.39.96-2.6 0-4.8-1.76-5.6-4.12H1.07v2.59C2.72 17.76 6.1 20 10 20z" fill="#34A853"/>
            <path d="M4.4 11.9c-.2-.6-.32-1.24-.32-1.9s.11-1.3.32-1.9V5.51H1.07A9.98 9.98 0 0 0 0 10c0 1.62.39 3.15 1.07 4.49L4.4 11.9z" fill="#FBBC05"/>
            <path d="M10 3.98c1.47 0 2.79.5 3.83 1.5l2.87-2.87C14.96.9 12.7 0 10 0 6.1 0 2.72 2.24 1.07 5.51L4.4 8.1C5.2 5.74 7.4 3.98 10 3.98z" fill="#EA4335"/>
          </svg>
          Continue with Google
        </button>
        <button
          onClick={onSignIn}
          className="flex items-center justify-center gap-3 h-[52px] rounded-full font-semibold text-[15px] active:opacity-90 transition-opacity"
          style={{ background: '#FFE3D4', color: '#FF7A45' }}
        >
          <svg width="20" height="20" viewBox="0 0 24 24" fill="currentColor">
            <path d="M20 4H4c-1.1 0-2 .9-2 2v12c0 1.1.9 2 2 2h16c1.1 0 2-.9 2-2V6c0-1.1-.9-2-2-2zm0 4l-8 5-8-5V6l8 5 8-5v2z"/>
          </svg>
          Continue with Email
        </button>
      </div>

      {/* Legal */}
      <p className="mt-6 text-center text-[12px] text-ink-tertiary leading-relaxed">
        By continuing you agree to our Terms of Service<br/>and Privacy Policy.
      </p>
    </div>
  )
}
