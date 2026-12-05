-- ORDERRP regression tests, 05/12/2026.
-- Run in a fresh APPSDEMO SQL*Plus session after compiling the package.
-- Temporary product and price records are rolled back on success or failure.
SET SERVEROUTPUT ON SIZE UNLIMITED
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK
DECLARE
  l_prodid product.prodid%TYPE;
  l_today DATE := TRUNC(SYSDATE);
  l_passed PLS_INTEGER := 0;
  PROCEDURE check_price(p_name VARCHAR2, p_actual NUMBER, p_expected NUMBER) IS
  BEGIN
    IF p_actual IS NULL OR p_actual <> p_expected THEN
      RAISE_APPLICATION_ERROR(-20000, p_name || ': expected ' || p_expected ||
                              ', got ' || NVL(TO_CHAR(p_actual),'NULL'));
    END IF;
    l_passed := l_passed + 1;
    DBMS_OUTPUT.PUT_LINE('PASS: ' || p_name);
  END;
BEGIN
  SAVEPOINT price_test_start;
  -- Reserve an unused negative product ID without advancing the product sequence.
  FOR i IN 1 .. 999999 LOOP
    BEGIN
      INSERT INTO product(prodid, descrip) VALUES (-i, 'PRICEONDATE regression');
      l_prodid := -i;
      EXIT;
    EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN NULL;
    END;
  END LOOP;
  IF l_prodid IS NULL THEN
    RAISE_APPLICATION_ERROR(-20000, 'No unused test product ID');
  END IF;
  INSERT INTO price(prodid, stdprice, minprice, startdate, enddate)
    VALUES (l_prodid, 80, 70, l_today-30, l_today-20);
  INSERT INTO price(prodid, stdprice, minprice, startdate, enddate)
    VALUES (l_prodid, 100, 90, l_today-10, NULL);
  INSERT INTO price(prodid, stdprice, minprice, startdate, enddate)
    VALUES (l_prodid, 120, 110, l_today+10, l_today+20);

  check_price('Before first price', orderrp.priceondate(l_prodid,l_today-31),0);
  check_price('Historical start date inclusive', orderrp.priceondate(l_prodid,l_today-30),80);
  check_price('Historical end date inclusive', orderrp.priceondate(l_prodid,l_today-20),80);
  check_price('Gap after expired price', orderrp.priceondate(l_prodid,l_today-19),0);
  check_price('Open-ended historical price', orderrp.priceondate(l_prodid,l_today-5),100);
  check_price('Current price on date', orderrp.priceondate(l_prodid,l_today),100);
  check_price('Open-ended future price', orderrp.priceondate(l_prodid,l_today+1),100);
  check_price('Future overlapping price start', orderrp.priceondate(l_prodid,l_today+10),120);
  check_price('Future overlapping price end', orderrp.priceondate(l_prodid,l_today+20),120);
  check_price('Open-ended price after future expiry', orderrp.priceondate(l_prodid,l_today+21),100);
  check_price('NULL date defaults to current date', orderrp.priceondate(l_prodid,NULL),100);
  check_price('Omitted date defaults to current date', orderrp.priceondate(l_prodid),100);
  check_price('CURRENTPRICE unchanged', orderrp.currentprice(l_prodid),100);
  check_price('MINPRICE unchanged', orderrp.minprice(l_prodid),90);
  ROLLBACK TO price_test_start;
  DBMS_OUTPUT.PUT_LINE('ORDERRP tests: ' || l_passed || ' passed, 0 failed');
  DBMS_OUTPUT.PUT_LINE('Temporary data rolled back.');
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK TO price_test_start;
    RAISE;
END;
/
