import {
  motion,
  useMotionTemplate,
  useMotionValue,
  useReducedMotion,
  useSpring,
  useTransform,
} from "framer-motion";
import { useEffect, useRef, useState, type MouseEvent, type ReactNode } from "react";
import { cn } from "@/lib/utils";

type GlassCard3DProps = {
  children: ReactNode;
  className?: string;
  wrapperClassName?: string;
  contentClassName?: string;
  maxTilt?: number;
  disabled?: boolean;
};

/**
 * Architectural 3D Glassmorphism card wrapper with GPU-accelerated cursor tilt
 * and subtle golden specular sheen. Automatically disables 3D tilt when the user
 * prefers reduced motion or interacts via coarse touch pointers.
 */
export function GlassCard3D({
  children,
  className,
  wrapperClassName,
  contentClassName,
  maxTilt = 4,
  disabled = false,
}: GlassCard3DProps) {
  const cardRef = useRef<HTMLDivElement>(null);
  const prefersReduced = useReducedMotion();
  const [isCoarsePointer, setIsCoarsePointer] = useState(false);
  const [hovered, setHovered] = useState(false);

  useEffect(() => {
    if (typeof window === "undefined" || typeof window.matchMedia !== "function") return;
    const mq = window.matchMedia("(pointer: coarse)");
    const update = () => setIsCoarsePointer(mq.matches);
    update();
    mq.addEventListener("change", update);
    return () => mq.removeEventListener("change", update);
  }, []);

  const tiltActive = !disabled && !prefersReduced && !isCoarsePointer;

  const rawX = useMotionValue(0.5);
  const rawY = useMotionValue(0.5);

  const smoothX = useSpring(rawX, { stiffness: 220, damping: 24, mass: 0.5 });
  const smoothY = useSpring(rawY, { stiffness: 220, damping: 24, mass: 0.5 });

  const rotateX = useTransform(smoothY, [0, 1], [maxTilt, -maxTilt]);
  const rotateY = useTransform(smoothX, [0, 1], [-maxTilt, maxTilt]);

  const glowX = useTransform(smoothX, [0, 1], [0, 100]);
  const glowY = useTransform(smoothY, [0, 1], [0, 100]);
  const specularBg = useMotionTemplate`radial-gradient(420px circle at ${glowX}% ${glowY}%, rgba(212, 175, 55, 0.14), transparent 65%)`;

  const handleMouseMove = (e: MouseEvent<HTMLDivElement>) => {
    if (!tiltActive || !cardRef.current) return;
    const rect = cardRef.current.getBoundingClientRect();
    if (rect.width <= 0 || rect.height <= 0) return;
    rawX.set(Math.min(1, Math.max(0, (e.clientX - rect.left) / rect.width)));
    rawY.set(Math.min(1, Math.max(0, (e.clientY - rect.top) / rect.height)));
  };

  const handleMouseEnter = () => {
    if (tiltActive) setHovered(true);
  };

  const handleMouseLeave = () => {
    setHovered(false);
    rawX.set(0.5);
    rawY.set(0.5);
  };

  return (
    <div style={tiltActive ? { perspective: 1100 } : undefined} className={cn("relative", wrapperClassName)}>
      <motion.div
        ref={cardRef}
        onMouseMove={tiltActive ? handleMouseMove : undefined}
        onMouseEnter={tiltActive ? handleMouseEnter : undefined}
        onMouseLeave={tiltActive ? handleMouseLeave : undefined}
        style={
          tiltActive
            ? {
                rotateX,
                rotateY,
                transformStyle: "preserve-3d",
                willChange: "transform",
              }
            : undefined
        }
        className={cn(
          "glass-card-3d relative overflow-hidden",
          className,
        )}
      >
        {tiltActive && (
          <motion.div
            aria-hidden="true"
            className="pointer-events-none absolute inset-0 z-20 transition-opacity duration-300"
            style={{
              background: specularBg,
              opacity: hovered ? 1 : 0,
            }}
          />
        )}
        <div className={cn("relative z-10 h-full w-full", contentClassName)}>
          {children}
        </div>
      </motion.div>
    </div>
  );
}
