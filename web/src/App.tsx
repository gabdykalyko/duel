import { BrowserRouter, Navigate, Route, Routes } from "react-router-dom"
import { AuthProvider } from "./auth"
import Layout from "./components/Layout"
import ProtectedRoute from "./components/ProtectedRoute"
import LoginPage from "./pages/LoginPage"
import SignupPage from "./pages/SignupPage"
import LeaderboardPage from "./pages/LeaderboardPage"
import MePage from "./pages/MePage"
import ChallengesPage from "./pages/ChallengesPage"
import PlayerPage from "./pages/PlayerPage"
import ConversationsPage from "./pages/ConversationsPage"
import ChatPage from "./pages/ChatPage"
import "./i18n"

export default function App() {
  return (
    <BrowserRouter>
      <AuthProvider>
        <Routes>
          <Route element={<Layout />}>
            <Route index element={<Navigate to="/leaderboard" replace />} />
            <Route path="/leaderboard" element={<LeaderboardPage />} />
            <Route path="/players/:id" element={<PlayerPage />} />
            <Route path="/login" element={<LoginPage />} />
            <Route path="/signup" element={<SignupPage />} />
            <Route element={<ProtectedRoute />}>
              <Route path="/me" element={<MePage />} />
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
