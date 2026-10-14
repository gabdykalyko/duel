import { BrowserRouter, Navigate, Route, Routes } from "react-router-dom"
import { AuthProvider, useAuth } from "./auth"
import Layout from "./components/Layout"
import ProtectedRoute from "./components/ProtectedRoute"
import LoginPage from "./pages/LoginPage"
import LeaderboardPage from "./pages/LeaderboardPage"
import MePage from "./pages/MePage"
import ChallengesPage from "./pages/ChallengesPage"
import OpenGamesPage from "./pages/OpenGamesPage"
import ArenaPage from "./pages/ArenaPage"
import LegalPage from "./pages/LegalPage"
import LeaguePage from "./pages/LeaguePage"
import WhatsNewPage from "./pages/WhatsNewPage"
import FaqPage from "./pages/FaqPage"
import PlayerPage from "./pages/PlayerPage"
import ConversationsPage from "./pages/ConversationsPage"
import ChatPage from "./pages/ChatPage"
import OnboardingPage from "./pages/OnboardingPage"
import RatingPage from "./pages/RatingPage"
import AboutPage from "./pages/AboutPage"
import RulesPage from "./pages/RulesPage"
import WelcomePage from "./pages/WelcomePage"
import InvitePage from "./pages/InvitePage"
import "./i18n"

// Signed out, the front door is the pitch; signed in, it is the leaderboard.
function Home() {
  const { user, loading } = useAuth()
  if (loading) return null
  return user ? <Navigate to="/leaderboard" replace /> : <WelcomePage />
}

export default function App() {
  return (
    <BrowserRouter>
      <AuthProvider>
        <Routes>
          <Route element={<Layout />}>
            <Route index element={<Home />} />
            <Route path="/login" element={<LoginPage />} />
            {/* Signing up and signing in are the same screen now. */}
            <Route path="/signup" element={<Navigate to="/login" replace />} />
            <Route path="/rating" element={<RatingPage />} />
            <Route path="/about" element={<AboutPage />} />
            <Route path="/rules" element={<RulesPage />} />
            <Route path="/whats-new" element={<WhatsNewPage />} />
            <Route path="/faq" element={<FaqPage />} />
            <Route path="/terms" element={<LegalPage id="terms" />} />
            <Route path="/privacy" element={<LegalPage id="privacy" />} />
            <Route path="/i/:token" element={<InvitePage />} />
            <Route element={<ProtectedRoute />}>
              <Route path="/leaderboard" element={<LeaderboardPage />} />
              <Route path="/players/:id" element={<PlayerPage />} />
              <Route path="/welcome" element={<OnboardingPage />} />
              <Route path="/me" element={<MePage />} />
              <Route path="/games" element={<OpenGamesPage />} />
              <Route path="/league" element={<LeaguePage />} />
              <Route path="/arenas/:id" element={<ArenaPage />} />
              <Route path="/challenges" element={<ChallengesPage />} />
              <Route path="/chat" element={<ConversationsPage />} />
              <Route path="/chat/:id" element={<ChatPage />} />
            </Route>
          </Route>
        </Routes>
      </AuthProvider>
    </BrowserRouter>
  )
}
