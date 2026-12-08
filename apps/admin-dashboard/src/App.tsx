import { Link, Route, Routes } from "react-router-dom";
import { Placeholder } from "./pages/Placeholder";

export default function App() {
  return (
    <div>
      <nav style={{ display: "flex", gap: 16, padding: 16, borderBottom: "1px solid #eee" }}>
        <strong>diSHip Admin</strong>
        <Link to="/login">Login</Link>
        <Link to="/">Dashboard</Link>
        <Link to="/vendors">Vendors</Link>
        <Link to="/orders">Orders</Link>
        <Link to="/riders">Riders</Link>
        <Link to="/analytics">Analytics</Link>
      </nav>

      <Routes>
        <Route path="/login" element={<Placeholder title="Login" />} />
        <Route path="/" element={<Placeholder title="Dashboard" />} />
        <Route path="/vendors" element={<Placeholder title="Vendor Management" />} />
        <Route path="/orders" element={<Placeholder title="Order Monitoring" />} />
        <Route path="/riders" element={<Placeholder title="Rider Management" />} />
        <Route path="/analytics" element={<Placeholder title="Basic Analytics" />} />
      </Routes>
    </div>
  );
}
