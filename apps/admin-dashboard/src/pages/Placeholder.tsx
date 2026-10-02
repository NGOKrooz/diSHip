interface PlaceholderProps {
  title: string;
}

export function Placeholder({ title }: PlaceholderProps) {
  return (
    <div style={{ padding: 24 }}>
      <h1>{title}</h1>
      <p>Placeholder screen - gooChop admin dashboard foundation milestone.</p>
    </div>
  );
}
