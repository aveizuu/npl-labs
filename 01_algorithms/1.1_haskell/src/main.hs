module Main where

import System.IO (hFlush, stdout)
import Text.Printf (printf)
import Text.Read (readMaybe)

data Interval = Iv Double Double deriving (Show)

ivWidth :: Interval -> Double
ivWidth (Iv a b) = b - a

addIv :: Interval -> Interval -> Interval
addIv (Iv a b) (Iv c d) = Iv (a + c) (b + d)

mulIv :: Interval -> Interval -> Interval
mulIv (Iv a b) (Iv c d) =
  let ps = [a * c, a * d, b * c, b * d]
  in Iv (minimum ps) (maximum ps)

powIv :: Interval -> Int -> Interval
powIv _ 0 = Iv 1.0 1.0
powIv iv 1 = iv
powIv (Iv a b) n
  | even n =
      if a <= 0.0 && b >= 0.0
        then Iv 0.0 (max (a ^ n) (b ^ n))
        else Iv (min (a ^ n) (b ^ n)) (max (a ^ n) (b ^ n))
  | otherwise = Iv (a ^ n) (b ^ n)

evalPoly :: [Double] -> Double -> Double
evalPoly coeffs x =
  let deg = length coeffs - 1
  in sum [c * (x ^ p) | (c, p) <- zip coeffs [deg, deg - 1 .. 0]]

evalPolyIv :: [Double] -> Interval -> Interval
evalPolyIv coeffs iv =
  let deg = length coeffs - 1
      terms = [mulIv (Iv c c) (powIv iv p) | (c, p) <- zip coeffs [deg, deg - 1 .. 0]]
  in foldl addIv (Iv 0.0 0.0) terms

-- Состояние поиска: (лучший x, лучшее значение, лучший интервал, число отсечений)
type State = (Double, Double, Interval, Int)

bnb :: [Double] -> Double -> Interval -> State -> State
bnb coeffs eps iv@(Iv a b) (bestX, bestVal, bestIv, pruned) =
  let Iv lo _ = evalPolyIv coeffs iv
      mid = (a + b) / 2.0
      fMid = evalPoly coeffs mid
      (bx1, bv1, biv1) =
        if fMid < bestVal
          then (mid, fMid, iv)
          else (bestX, bestVal, bestIv)
  in if lo > bv1
       then (bx1, bv1, biv1, pruned + 1)
       else if (b - a) <= eps
         then
           let candidates = [(a, evalPoly coeffs a), (mid, fMid), (b, evalPoly coeffs b)]
               (lx, lv) = foldl1 (\p1@(_, v1) p2@(_, v2) -> if v2 < v1 then p2 else p1) candidates
           in if lv < bv1
                then (lx, lv, iv, pruned)
                else if bx1 >= a && bx1 <= b && (b - a) < ivWidth biv1
                  then (bx1, bv1, iv, pruned)
                  else (bx1, bv1, biv1, pruned)
         else
           let left  = Iv a mid
               right = Iv mid b
               Iv loL _ = evalPolyIv coeffs left
               Iv loR _ = evalPolyIv coeffs right
               (first, second) = if loL <= loR then (left, right) else (right, left)
               st1 = bnb coeffs eps first (bx1, bv1, biv1, pruned)
           in bnb coeffs eps second st1

prompt :: String -> IO String
prompt msg = putStr msg >> hFlush stdout >> getLine

parseDoubles :: String -> Maybe [Double]
parseDoubles s = traverse readMaybe (words s)

main :: IO ()
main = do
  sCoeffs <- prompt "Коэффициенты полинома от старшей степени к младшей (через пробел): "
  sBounds <- prompt "Границы отрезка L R (через пробел): "
  sEps    <- prompt "Точность eps (> 0): "

  case (parseDoubles sCoeffs, parseDoubles sBounds, readMaybe sEps :: Maybe Double) of
    (Just coeffs, Just [l, r], Just eps)
      | not (null coeffs) && l < r && eps > 0 -> do
          let mid = (l + r) / 2.0
              initPts = [(l, evalPoly coeffs l), (mid, evalPoly coeffs mid), (r, evalPoly coeffs r)]
              (x0, v0) = foldl1 (\p1@(_, v1) p2@(_, v2) -> if v2 < v1 then p2 else p1) initPts
              (xMin, fMin, Iv resA resB, pruned) = bnb coeffs eps (Iv l r) (x0, v0, Iv l r, 0)
          putStrLn "\n--- Результат ---"
          printf "Интервал локализации: [%.6f, %.6f] (ширина %.6f)\n" resA resB (resB - resA)
          printf "Приближённый x_min:   %.6f\n" xMin
          printf "Значение P(x_min):    %.6f\n" fMin
          printf "Отсечено ветвей:      %d\n" pruned
      | otherwise -> putStrLn "Ошибка: проверьте, что коэффициенты не пусты, L < R и eps > 0."
    _ -> putStrLn "Ошибка формата входных данных."