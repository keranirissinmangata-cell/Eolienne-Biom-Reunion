%% SIMULATION ÉOLIENNE BIOMIMÉTIQUE INSTRUMENTÉE

% Auteur      : IRISSIN MANGATA Keran
% Formation   : L2 Sciences pour l'Ingénieur
% Date        : 2026
% Description : Simulation MATLAB du fonctionnement énergétique 
%               + système de contrôle d'une éolienne biomimétique
%               adaptée aux conditions cycloniques de La Réunion.

%% Composants simulés :

%   - Générateur C-6045
%   - Pont de diodes + condensateur 470µF
%   - Batterie Li-ion 18650 + module TP4056
%   - Logique de contrôle Arduino Uno
%   - Relais de délestage (protection surcharge batterie)
%   - Relais de freinage électromagnétique (protection cyclone)

%% Figures générées :

%   Figure 1 : Profil de vent tropical à La Réunion
%   Figure 2 : Vitesse rotor + Tension générateur (avec freinage)
%   Figure 3 : Cheminement du signal électrique
%   Figure 4 : État batterie + Logique de contrôle Arduino
%   Figure 5 : Déclenchement du freinage cyclone (Zoom)


%% Nettoyage de l'environnement MATLAB

clear;    % supprime toutes les variables en mémoire
close all;    % ferme toutes les figures ouvertes
clc;          % nettoie la console


%% SECTION 1 : PARAMÈTRES GLOBAUX DE LA SIMULATION

% Ke est la constante de tension du générateur (loi de Faraday)
% Relation : Tension = Ke × Vitesse_rotor
% Valeur réelle : Ke = 1/KV = 1/4500 = 0.000222 V/tr/min
% Valeur pédagogique utilisée pour simulation lisible : Ke = 0.05
% Justification : le convertisseur Boost élève la tension dans le système réel
Ke = 0.05;  % V par tr/min (valeur pédagogique)

% Paramètres de la batterie Li-ion 18650
capacite_bat = 3400;  % capacité en mAh (valeur typique 18650)
V_min        = 3.0;   % tension minimale en V (batterie vide)
V_max        = 4.2;   % tension maximale en V (batterie pleine, limite TP4056)

% Seuils de contrôle Arduino
seuil_cyclone   = 15;  % (m/s -vitesse vent) : au dessus -> freinage électromagnétique activé
seuil_delestage = 95;  % (% - capacité batterie) : au dessus -> relais délestage activé


%% SECTION 2 : VECTEURS DE TEMPS

% Temps court (100s) : pour phénomènes éléctriques rapides
% Pas de 0.1s suffisant pour voir les variations de vent et tension
t = 0:0.1:100;

% Temps long (20000s ≈ 5.5 heures) : pour charge batterie
% La batterie Li-ion met plusieurs heures à se charger
% 20000s permet de voir la charge complète ET le déclenchement du délestage
t_bat = 0:1:20000;

% Temps très fin zoom (0.2s) : pour voir les sinusoïdes à 50Hz
% A 50Hz, une période = 0.02s
% Pas de 0.001s (1ms) permet de voir 20 périodes proprement sur 0.2s
t_AC_zoom = 0:0.001:0.2;

% Temps fin long (2s) : pour voir la stabilisation du condensateur
% La constante de temps RC = 100 × 470e-6 = 0.047s
% Sur 2s on voit clairement la stabilisation complète
t_AC_long = 0:0.001:2;

% Temps très fin sur 100s : pour signal AC réel avec enveloppe sinusoïde variable
% Nécessaire pour calculer la tension AC avec amplitude qui suit le vent
t_AC_reel = 0:0.001:100;


%% SECTION 3 : PROFIL DE VENT TROPICAL 

% Le profil de vent est construit comme une superposition de phénomènes :
%
% 1. Composante de base : 3 m/s (vent minimum à La Réunion)
% 2. Variations lentes : 4*sin(0.1*t) -> grandes oscillations (alizés)
% 3. Turbulences rapides : 2*sin(0.3*t) -> petites rafales
% 4. Épisode cyclonique : modélisé par deux gaussiennes exp()
%    - exp() crée une courbe en cloche : montée et descente progressive
%    - Plus réaliste qu'un échelon carré
%    - Pic à t=72s et t=78s pour simuler les deux passages de l'œil
%
% abs() appliqué aux oscillations pour éviter les vitesses négatives
% (une vitesse de vent ne peut pas être négative physiquement)

vent = 3 + abs(4*sin(0.1*t) + 2*sin(0.3*t)) + ...
       22 * exp(-((t-72).^2)/8) + ...
       22 * exp(-((t-78).^2)/8);

% Même profil sur t_bat (20000s) avec fréquences adaptées
% Les fréquences sont divisées par 2 pour que les oscillations
% restent visibles sur une échelle de temps plus longue
vent_bat = 3 + abs(4*sin(0.05*t_bat) + 2*sin(0.1*t_bat)) + ...
           22 * exp(-((t_bat-7200).^2)/80000) + ...
           22 * exp(-((t_bat-7800).^2)/80000);

% Même profil sur t_AC_reel (résolution fine pour signal AC)
vent_reel = 3 + abs(4*sin(0.1*t_AC_reel) + 2*sin(0.3*t_AC_reel)) + ...
            22 * exp(-((t_AC_reel-72).^2)/8) + ...
            22 * exp(-((t_AC_reel-78).^2)/8);


%% SECTION 4 : CONVERSION VENT -> ROTOR -> TENSION GÉNÉRATEUR

% Vent vers vitesse rotor
% Relation proportionnelle : 1 m/s de vent = 30 tr/min
% Coefficient empirique basé sur le diamètre des pales et le rapport de vitesse
vitesse_rotor = 30 * vent;      % tr/min (sur 100s)
vitesse_rotor_bat = 30 * vent_bat;  % tr/min (sur 20000s)

% Vitesse rotor vers tension générateur
% Loi de Faraday : Tension = Ke × Vitesse_rotor
% Le générateur C-6045 produit une tension proportionnelle à sa vitesse
tension     = Ke * vitesse_rotor;      % V (enveloppe, sur 100s)
tension_bat_gen = Ke * vitesse_rotor_bat;  % V (sur 20000s)

% Application du freinage cyclone sur 100s
% Quand vent > seuil_cyclone : Arduino active le freinage
% -> rotor freiné -> tension chute à 0V
vitesse_rotor_freinee        = vitesse_rotor;
tension_freinee              = tension;
vitesse_rotor_freinee(vent > seuil_cyclone) = 0;
tension_freinee(vent > seuil_cyclone)       = 0;


%% SECTION 5 : REDRESSEMENT ET FILTRAGE DU SIGNAL

% Signal AC sur t_AC_zoom (0.2s) 
% Le générateur produit une tension alternative sinusoïdale à 50Hz
% Amplitude fixée à 10V pour illustration du principe de redressement
tension_AC_zoom = 10 * sin(2*pi*50*t_AC_zoom);

% Pont de diodes : redressement double alternance
% abs() retourne les alternances négatives vers le positif
% Résultat : tension toujours positive, fréquence doublée à 100Hz
tension_redressee_zoom = abs(tension_AC_zoom);

% -- Signal AC sur t_AC_long (2s) pour voir stabilisation condensateur --
tension_AC_long        = 10 * sin(2*pi*50*t_AC_long);
tension_redressee_long = abs(tension_AC_long);

% Simulation du condensateur 470µF
% Le condensateur se charge et se décharge selon l'équation :
% dV/dt = (V_entree - V_sortie) / RC (Phénomène continu)
%
% Discrétisée : V(i) = V(i-1) + (dt/RC) × (V_entree(i) - V(i-1))
% On découpe le temps en petits pas dt et on calcule la tension pas à pas.
%
%     - V(i) = tension de sortie au pas actuel (ce qu'on calcule)
%     - V(i-1) = tension de sortie au pas précédent (déjà connu)
%     - dt = durée d'un pas de temps.
%     - V_entree(i) = tension d'entrée à ce pas
%     - (V_entree(i) - V(i-1)) = écart entre entrée et sortie
%                                -> si > 0 : le condensateur se charge
%                                -> si < 0 : le condensateur se décharge

R     = 100;      % résistance de charge en ohms
C     = 470e-6;   % capacité en farads (470 µF)
RC    = R * C;    % constante de temps en secondes (= 0.047s)
dt_AC = 0.001;    % pas de temps en secondes

tension_lissee    = zeros(1, length(t_AC_long));
tension_lissee(1) = 0;  % condensateur initialement déchargé

for i = 2:length(t_AC_long)
    % Équation de charge/décharge du condensateur
    tension_lissee(i) = tension_lissee(i-1) + ...
        (dt_AC/RC) * (tension_redressee_long(i) - tension_lissee(i-1));
end

% Filtrage simple sur t_bat pour calcul batterie
% movmean() simule l'effet lissant du condensateur sur le signal global
tension_filtree_bat = movmean(tension_bat_gen, 10);


%% SECTION 6 : SIGNAL AC RÉEL AVEC AMPLITUDE VARIABLE

% Calcul de l'amplitude réelle sur t_AC_reel
% L'amplitude du signal AC suit l'enveloppe de tension calculée
vitesse_reel   = 30 * vent_reel;
amplitude_reel = Ke * vitesse_reel;

% Signal AC réel : sinusoïde dont l'amplitude varie avec le vent
tension_AC_reel = amplitude_reel .* sin(2*pi*50*t_AC_reel);

% Application du freinage sur le signal AC réel
% Quand vent > seuil_cyclone -> tension chute à 0V (freinage activé)
tension_AC_avec_freinage = tension_AC_reel;
amplitude_avec_freinage  = amplitude_reel;
tension_AC_avec_freinage(t_AC_reel >= 70) = 0;
amplitude_avec_freinage(t_AC_reel  >= 70) = 0;


%% SECTION 7 : SIMULATION BATTERIE + LOGIQUE DE CONTRÔLE ARDUINO

% Initialisation des vecteurs
SOC_controle     = zeros(1, length(t_bat));  % état de charge en %
V_bat_controle   = zeros(1, length(t_bat));  % tension batterie en V
relais_delestage = zeros(1, length(t_bat));  % 0=OFF, 1=ON
relais_freinage  = double(vent_bat > seuil_cyclone); % 0=OFF, 1=ON

% Conditions initiales
% La batterie démarre à 20% (batterie partiellement chargée)
SOC_controle(1)   = 20;
V_bat_controle(1) = V_min + (V_max - V_min) * 20/100;

% Boucle de simulation temporelle
% À chaque pas de temps, l'Arduino prend une décision selon les capteurs
for i = 2:length(t_bat)

    %% DÉCISION 1 : Freinage cyclone
    % Si vent > 15 m/s -> freinage activé -> production stoppée
    % La batterie s'autodécharge légèrement (Arduino + capteurs consomment)
    if relais_freinage(i) == 1
        delta_SOC = -0.001;      % légère autodécharge pendant cyclone
        relais_delestage(i) = 0; % délestage inactif pendant cyclone

    %% DÉCISION 2 : Délestage batterie pleine 
    % Si SOC > 95% → batterie pleine → on arrête de charger
    % Le relais délestage dirige l'énergie vers la résistance de dissipation
    elseif SOC_controle(i-1) >= seuil_delestage
        delta_SOC = 0;           % plus de charge
        relais_delestage(i) = 1; % délestage actif

    %% DÉCISION 3 : Charge normale
    % Si tension disponible > tension minimale batterie -> on charge
    % Le module TP4056 limite le courant à 1000mA maximum
    elseif tension_filtree_bat(i) > V_min
        % Courant de charge proportionnel à la tension disponible
        % Limité à 1000mA par le TP4056
        courant = min(1000, tension_filtree_bat(i) * 200); % mA

        % Calcul de la variation de SOC
        % delta_SOC = (courant × temps) / (capacité × 3600) × 100
        % ÷3600 pour convertir les mAh en mAs (secondes)
        delta_SOC = (courant * 1) / (capacite_bat * 3600) * 100;
        relais_delestage(i) = 0;

    %% DÉCISION 4 : Pas assez de tension
    else
        delta_SOC = 0;
    end

    % Mise à jour du SOC (limité entre 0% et 100%)
    SOC_controle(i) = min(100, max(0, SOC_controle(i-1) + delta_SOC));

    % Tension batterie en fonction du SOC
    % Relation linéaire simplifiée entre V_min et V_max
    V_bat_controle(i) = V_min + (V_max - V_min) * SOC_controle(i)/100;
end


%% SECTION 8 : AFFICHAGE GRAPHIQUE

%% FIGURE 1 : PROFIL DE VENT TROPICAL

figure;
plot(t, vent, 'b', 'LineWidth', 1.5);
xlabel('Temps (s)');
ylabel('Vitesse du vent (m/s)');
title('Figure 1 - Profil de vent tropical - La Réunion');
yline(seuil_cyclone, 'r--', 'Seuil cyclone (15 m/s)');
legend('Vitesse vent', 'Seuil sécurité');
grid on;


%% FIGURE 2 : VITESSE ROTOR + TENSION GÉNÉRATEUR (AVEC FREINAGE)

figure;

subplot(2,1,1);
plot(t, vitesse_rotor_freinee, 'g', 'LineWidth', 1.5);
xlabel('Temps (s)');
ylabel('Vitesse rotor (tr/min)');
title('Figure 2a - Vitesse de rotation du rotor (avec freinage cyclone)');
yline(seuil_cyclone*30, 'r--', 'Seuil freinage (450 tr/min)');
grid on;

subplot(2,1,2);
plot(t, tension_freinee, 'r', 'LineWidth', 1.5);
xlabel('Temps (s)');
ylabel('Tension (V)');
title('Figure 2b - Tension générée par le C-6045 (enveloppe)');
grid on;


%% FIGURE 3 : CHEMINEMENT DU SIGNAL ÉLECTRIQUE

figure;

% 3a : Tension alternative brute du générateur (zoom 0.2s)
subplot(3,1,1);
plot(t_AC_zoom, tension_AC_zoom, 'b', 'LineWidth', 1.5);
xlabel('Temps (s)');
ylabel('Tension AC (V)');
title('Figure 3a - Tension alternative du générateur (50Hz, zoom 0.2s)');
grid on;

% 3b : Après pont de diodes - redressement double alternance (zoom 0.2s)
subplot(3,1,2);
plot(t_AC_zoom, tension_redressee_zoom, 'm', 'LineWidth', 1.5);
xlabel('Temps (s)');
ylabel('Tension redressée (V)');
title('Figure 3b - Après pont de diodes : redressement double alternance');
grid on;

% 3c : Après condensateur 470µF - lissage et stabilisation (2s)
subplot(3,1,3);
plot(t_AC_long, tension_lissee, 'r', 'LineWidth', 1.5);
xlabel('Temps (s)');
ylabel('Tension lissée (V)');
title('Figure 3c - Après condensateur 470µF : stabilisation de la tension DC');
yline(max(tension_lissee)*0.99, 'k--', 'Tension stabilisée');
grid on;


%% FIGURE 4 : BATTERIE + LOGIQUE DE CONTRÔLE ARDUINO

figure;

% 4a : État de charge batterie
subplot(3,1,1);
plot(t_bat, SOC_controle, 'g', 'LineWidth', 1.5);
xlabel('Temps (s)');
ylabel('SOC (%)');
title('Figure 4a - État de charge batterie Li-ion 18650 (avec contrôle Arduino)');
yline(seuil_delestage, 'r--', 'Seuil délestage 95%');
yline(20, 'b--', 'Minimum 20%');
patch([7000 8000 8000 7000], [0 0 100 100], 'r', ...
      'FaceAlpha', 0.1, 'EdgeColor', 'none');
text(7200, 85, 'CYCLONE', 'Color', 'r', 'FontWeight', 'bold');
grid on;

% 4b : Relais délestage
subplot(3,1,2);
plot(t_bat, relais_delestage, 'r', 'LineWidth', 2);
xlabel('Temps (s)');
ylabel('État');
title('Figure 4b - Relais délestage (ON = batterie pleine > 95%)');
ylim([-0.2 1.5]);
yticks([0 1]); yticklabels({'OFF','ON'});
patch([7000 8000 8000 7000], [-0.2 -0.2 1.5 1.5], 'r', ...
      'FaceAlpha', 0.1, 'EdgeColor', 'none');
grid on;

% 4c : Relais freinage cyclone
subplot(3,1,3);
plot(t_bat, relais_freinage, 'b', 'LineWidth', 2);
xlabel('Temps (s)');
ylabel('État');
title('Figure 4c - Relais freinage cyclone (ON = vent > 15 m/s)');
ylim([-0.2 1.5]);
yticks([0 1]); yticklabels({'OFF','ON'});
patch([7000 8000 8000 7000], [-0.2 -0.2 1.5 1.5], 'r', ...
      'FaceAlpha', 0.1, 'EdgeColor', 'none');
grid on;


%% FIGURE 5 : ZOOM - DÉCLENCHEMENT DU FREINAGE CYCLONE

idx = t_AC_reel >= 69.5 & t_AC_reel <= 71;

figure;

% 5a : Signal AC avec chute à zéro
subplot(2,1,1);
plot(t_AC_reel(idx), tension_AC_avec_freinage(idx), 'b', 'LineWidth', 1);
hold on;
plot(t_AC_reel(idx), amplitude_avec_freinage(idx),  'r', 'LineWidth', 2);
plot(t_AC_reel(idx), -amplitude_avec_freinage(idx), 'r', 'LineWidth', 2);
xline(70, 'k--', 'Freinage activé', 'LineWidth', 2);
xlabel('Temps (s)');
ylabel('Tension (V)');
title('Figure 5a - Tension AC réelle : chute au déclenchement du freinage');
legend('Tension AC', 'Enveloppe +', 'Enveloppe -', 'Déclenchement');
grid on;

% 5b : Tension redressée avec chute à zéro
subplot(2,1,2);
plot(t_AC_reel(idx), abs(tension_AC_avec_freinage(idx)), 'm', 'LineWidth', 1);
hold on;
plot(t_AC_reel(idx), amplitude_avec_freinage(idx), 'r', 'LineWidth', 2);
xline(70, 'k--', 'Freinage activé', 'LineWidth', 2);
xlabel('Temps (s)');
ylabel('Tension redressée (V)');
title('Figure 5b - Tension redressée : arrêt production pendant cyclone');
legend('Tension redressée', 'Enveloppe', 'Déclenchement');
grid on;